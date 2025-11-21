// ====================================================
// Project: MCP2Serial - Rust Implementation
// Description: Serial port communication and command handling
// License: MIT License
// ====================================================

use crate::config::{Command, Config};
use crate::error::{Mcp2SerialError, Result};
use serialport::SerialPort;
use std::io::{Read, Write};
use std::time::Duration;
use tracing::{debug, error, info, warn};

const VERSION: &str = env!("CARGO_PKG_VERSION");

pub struct SerialConnection {
    port: Option<Box<dyn SerialPort>>,
    is_loopback: bool,
    config: Config,
}

impl SerialConnection {
    pub fn new(config: Config) -> Self {
        Self {
            port: None,
            is_loopback: false,
            config,
        }
    }

    /// Connect to serial port or enable LOOP_BACK mode
    pub fn connect(&mut self) -> Result<()> {
        // Check for LOOP_BACK mode
        if let Some(port_name) = &self.config.serial.port {
            if port_name == "LOOP_BACK" {
                info!("Using LOOP_BACK mode");
                self.is_loopback = true;
                return Ok(());
            }

            // Try configured port
            info!("Attempting to connect to configured port: {}", port_name);
            match self.open_port(port_name) {
                Ok(port) => {
                    info!("Connected to configured port: {}", port_name);
                    self.port = Some(port);
                    return Ok(());
                }
                Err(e) => {
                    error!("Failed to connect to configured port {}: {}", port_name, e);
                    return Err(Mcp2SerialError::Serial(e));
                }
            }
        }

        // Auto-detect available ports
        info!("No port configured, searching for available ports...");
        let ports = serialport::available_ports()
            .map_err(|e| Mcp2SerialError::Config(format!("Failed to list ports: {}", e)))?;

        if ports.is_empty() {
            return Err(Mcp2SerialError::Config(
                "No serial ports available".to_string(),
            ));
        }

        info!(
            "Found ports: {}",
            ports
                .iter()
                .map(|p| p.port_name.as_str())
                .collect::<Vec<_>>()
                .join(", ")
        );

        // Try each port
        for port_info in ports {
            match self.open_port(&port_info.port_name) {
                Ok(port) => {
                    info!("Connected to port: {}", port_info.port_name);
                    self.port = Some(port);
                    return Ok(());
                }
                Err(_) => continue,
            }
        }

        Err(Mcp2SerialError::Config(
            "Failed to connect to any available serial port".to_string(),
        ))
    }

    fn open_port(&self, port_name: &str) -> std::result::Result<Box<dyn SerialPort>, serialport::Error> {
        let timeout = Duration::from_secs_f32(self.config.serial.timeout);
        serialport::new(port_name, self.config.serial.baud_rate)
            .timeout(timeout)
            .open()
    }

    /// Send command and receive response
    pub fn send_command(
        &mut self,
        command: &Command,
        arguments: &std::collections::HashMap<String, String>,
    ) -> Result<String> {
        // Ensure connection
        if !self.is_loopback && self.port.is_none() {
            info!("No active connection, attempting to connect...");
            self.connect()?;
        }

        // Format command
        let mut cmd_str = command.command.clone();
        for (key, value) in arguments {
            cmd_str = cmd_str.replace(&format!("{{{}}}", key), value);
        }

        // Ensure command ends with \r\n
        cmd_str = cmd_str.trim_end().to_string() + "\r\n";
        let cmd_bytes = cmd_str.as_bytes();

        info!("Sending command: {}", cmd_str.trim());
        debug!(
            "Command bytes ({} bytes): {}",
            cmd_bytes.len(),
            cmd_bytes
                .iter()
                .map(|b| format!("0x{:02X}", b))
                .collect::<Vec<_>>()
                .join(" ")
        );

        let responses = if self.is_loopback {
            // LOOP_BACK mode: echo command + OK response
            vec![
                cmd_str.clone(),
                format!("{}\r\n", self.config.serial.response_start_string),
            ]
        } else {
            // Real serial communication
            {
                let port = self.port.as_mut().unwrap();

                // Clear buffers
                port.clear(serialport::ClearBuffer::All)
                    .map_err(|e| Mcp2SerialError::Serial(e))?;

                // Send command
                port.write_all(cmd_bytes)?;
                port.flush()?;
            }

            // Wait for response
            std::thread::sleep(Duration::from_millis(100));

            // Read all responses
            self.read_responses()?
        };

        if responses.is_empty() {
            let error_msg = format!(
                "[MCP2Serial v{}] Command timeout - no response within {} second(s)\n\
                Command sent: {}\n\
                Command bytes ({} bytes): {}\n\
                Please check:\n\
                1. Device is powered and responding\n\
                2. Baud rate matches device settings\n\
                3. Serial connection is stable",
                VERSION,
                self.config.serial.read_timeout,
                cmd_str.trim(),
                cmd_bytes.len(),
                cmd_bytes
                    .iter()
                    .map(|b| format!("0x{:02X}", b))
                    .collect::<Vec<_>>()
                    .join(" ")
            );
            error!("{}", error_msg);
            return Err(Mcp2SerialError::Timeout(error_msg));
        }

        // Parse responses
        let first_line = responses[0].trim();
        debug!("Decoded first response: {}", first_line);

        // Check for response_start_string in second line
        if responses.len() > 1 {
            let second_line = responses[1].trim();
            if second_line.starts_with(&self.config.serial.response_start_string) {
                if command.need_parse {
                    return Ok(second_line.to_string());
                }
                return Ok(String::new());
            }
        }

        // Invalid response format
        let error_msg = format!(
            "[MCP2Serial v{}] Command execution failed.\n\
            Command sent: {}\n\
            Command bytes ({} bytes): {}\n\
            Responses received:\n{}\n\
            Possible reasons:\n\
            - Device echoed the command but did not send {} response\n\
            - Command format may be incorrect\n\
            - Device may be in wrong mode",
            VERSION,
            cmd_str.trim(),
            cmd_bytes.len(),
            cmd_bytes
                .iter()
                .map(|b| format!("0x{:02X}", b))
                .collect::<Vec<_>>()
                .join(" "),
            responses
                .iter()
                .enumerate()
                .map(|(i, r)| format!("{}. {}", i + 1, r))
                .collect::<Vec<_>>()
                .join("\n"),
            self.config.serial.response_start_string
        );
        warn!("{}", error_msg);
        Err(Mcp2SerialError::InvalidResponse(error_msg))
    }

    fn read_responses(&mut self) -> Result<Vec<String>> {
        let port = self.port.as_mut().unwrap();
        let mut responses = Vec::new();
        let mut buffer = vec![0u8; 1024];
        let timeout = Duration::from_secs_f32(self.config.serial.read_timeout);

        // Set read timeout
        port.set_timeout(timeout)?;

        loop {
            match port.read(&mut buffer) {
                Ok(n) if n > 0 => {
                    let data = String::from_utf8_lossy(&buffer[..n]);
                    debug!("Raw response: {:?}", data);

                    // Split by lines
                    for line in data.lines() {
                        if !line.is_empty() {
                            responses.push(line.to_string());
                        }
                    }

                    // Check if we have enough data
                    if responses.len() >= 2 {
                        break;
                    }
                }
                Ok(_) => break, // No more data
                Err(ref e) if e.kind() == std::io::ErrorKind::TimedOut => break,
                Err(e) => return Err(Mcp2SerialError::Io(e)),
            }
        }

        Ok(responses)
    }

    pub fn close(&mut self) {
        if let Some(port) = self.port.take() {
            info!("Closing serial port connection");
            drop(port);
        }
    }
}

impl Drop for SerialConnection {
    fn drop(&mut self) {
        self.close();
    }
}
