// ====================================================
// Project: MCP2Serial - Rust Implementation
// Description: Configuration loading and management
// License: MIT License
// ====================================================

use crate::error::Result;
use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use std::path::{Path, PathBuf};
use tracing::{debug, info, warn};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Command {
    pub command: String,
    pub need_parse: bool,
    #[serde(default)]
    pub prompts: Vec<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SerialConfig {
    pub port: Option<String>,
    #[serde(default = "default_baud_rate")]
    pub baud_rate: u32,
    #[serde(default = "default_timeout")]
    pub timeout: f32,
    #[serde(default = "default_read_timeout")]
    pub read_timeout: f32,
    #[serde(default = "default_response_start_string")]
    pub response_start_string: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Config {
    pub serial: SerialConfig,
    pub commands: HashMap<String, Command>,
}

fn default_baud_rate() -> u32 {
    115200
}

fn default_timeout() -> f32 {
    1.0
}

fn default_read_timeout() -> f32 {
    1.0
}

fn default_response_start_string() -> String {
    "OK".to_string()
}

impl Config {
    /// Load configuration from YAML file with fallback search paths
    pub fn load(config_name: &str) -> Result<Self> {
        let config_file = if config_name.ends_with("_config.yaml") {
            config_name.to_string()
        } else if config_name == "default" {
            "config.yaml".to_string()
        } else {
            format!("{}_config.yaml", config_name)
        };

        let config_paths = Self::get_config_search_paths(&config_file);

        for path in &config_paths {
            if path.exists() {
                match Self::load_from_path(path) {
                    Ok(config) => {
                        info!("Loaded configuration from: {}", path.display());
                        return Ok(config);
                    }
                    Err(e) => {
                        warn!("Failed to load config from {}: {}", path.display(), e);
                        continue;
                    }
                }
            }
        }

        info!("No config file found, using LOOP_BACK defaults");
        Ok(Self::default_loopback())
    }

    fn load_from_path(path: &Path) -> Result<Self> {
        let content = std::fs::read_to_string(path)?;
        let config: Config = serde_yaml::from_str(&content)?;
        debug!("Parsed configuration: {:?}", config);
        Ok(config)
    }

    fn get_config_search_paths(config_file: &str) -> Vec<PathBuf> {
        let mut paths = Vec::new();

        // 1. Specified path
        paths.push(PathBuf::from(config_file));

        // 2. Current working directory
        if let Ok(cwd) = std::env::current_dir() {
            paths.push(cwd.join(config_file));
        }

        // 3. User home directory
        if let Some(home) = dirs::home_dir() {
            paths.push(home.join(".mcp2serial").join(config_file));
        }

        // 4. System directories
        #[cfg(target_os = "windows")]
        {
            if let Ok(program_data) = std::env::var("ProgramData") {
                paths.push(PathBuf::from(program_data).join("mcp2serial").join(config_file));
            }
            if let Ok(local_app_data) = std::env::var("LOCALAPPDATA") {
                paths.push(PathBuf::from(local_app_data).join("mcp2serial").join(config_file));
            }
            if let Ok(app_data) = std::env::var("APPDATA") {
                paths.push(PathBuf::from(app_data).join("mcp2serial").join(config_file));
            }
        }

        #[cfg(not(target_os = "windows"))]
        {
            paths.push(PathBuf::from("/etc/mcp2serial").join(config_file));
        }

        paths
    }

    fn default_loopback() -> Self {
        Config {
            serial: SerialConfig {
                port: Some("LOOP_BACK".to_string()),
                baud_rate: 115200,
                timeout: 1.0,
                read_timeout: 1.0,
                response_start_string: "OK".to_string(),
            },
            commands: HashMap::new(),
        }
    }
}

impl Default for Config {
    fn default() -> Self {
        Self::default_loopback()
    }
}
