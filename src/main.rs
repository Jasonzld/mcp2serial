// ====================================================
// Project: MCP2Serial - Rust Implementation
// Description: High-performance MCP Serial Service for hardware control
// Repository: https://github.com/mcp2everything/mcp2serial.git
// License: MIT License
// Author: mcp2everything
// Copyright (c) 2024 mcp2everything
// ====================================================

mod config;
mod error;
mod serial;
mod server;

use clap::Parser;
use error::Result;
use server::McpServer;
use tracing::{error, info};
use tracing_subscriber::{fmt, EnvFilter};

const VERSION: &str = env!("CARGO_PKG_VERSION");

#[derive(Parser)]
#[command(name = "mcp2serial-rs")]
#[command(version = VERSION)]
#[command(about = "High-performance MCP Serial Service - Rust implementation", long_about = None)]
struct Cli {
    /// Configuration name (without _config.yaml suffix)
    #[arg(long, default_value = "default")]
    config: String,
}

#[tokio::main]
async fn main() -> Result<()> {
    // Initialize logging
    let filter = EnvFilter::try_from_default_env()
        .unwrap_or_else(|_| EnvFilter::new("info"));

    fmt()
        .with_env_filter(filter)
        .with_target(false)
        .with_thread_ids(false)
        .with_file(false)
        .with_line_number(false)
        .init();

    info!("MCP2Serial Rust v{}", VERSION);

    // Parse CLI arguments
    let cli = Cli::parse();

    // Load configuration
    let config = match config::Config::load(&cli.config) {
        Ok(cfg) => cfg,
        Err(e) => {
            error!("Failed to load configuration: {}", e);
            return Err(e);
        }
    };

    info!("Configuration loaded successfully");
    info!("Port: {:?}", config.serial.port);
    info!("Baud rate: {}", config.serial.baud_rate);
    info!("Commands: {}", config.commands.len());

    // Create and run MCP server
    let mut server = McpServer::new(config);

    match server.run().await {
        Ok(_) => {
            info!("Server stopped gracefully");
            Ok(())
        }
        Err(e) => {
            error!("Server error: {}", e);
            Err(e)
        }
    }
}
