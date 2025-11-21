// ====================================================
// Project: MCP2Serial - Rust Implementation
// Description: Error types and handling
// License: MIT License
// ====================================================

use thiserror::Error;

#[derive(Error, Debug)]
pub enum Mcp2SerialError {
    #[error("Configuration error: {0}")]
    Config(String),

    #[error("Serial port error: {0}")]
    Serial(#[from] serialport::Error),

    #[error("IO error: {0}")]
    Io(#[from] std::io::Error),

    #[error("YAML parsing error: {0}")]
    Yaml(#[from] serde_yaml::Error),

    #[error("Command not found: {0}")]
    CommandNotFound(String),

    #[error("Connection timeout: {0}")]
    Timeout(String),

    #[error("Invalid response: {0}")]
    InvalidResponse(String),

    #[error("MCP protocol error: {0}")]
    McpProtocol(String),
}

pub type Result<T> = std::result::Result<T, Mcp2SerialError>;
