// ====================================================
// Project: MCP2Serial - Rust Implementation
// Description: MCP server implementation with stdio transport
// License: MIT License
// ====================================================

use crate::config::Config;
use crate::error::Result;
use crate::serial::SerialConnection;
use regex::Regex;
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::collections::HashMap;
use std::sync::{Arc, Mutex};
use tokio::io::{AsyncBufReadExt, AsyncWriteExt, BufReader};
use tracing::{debug, error, info};

const VERSION: &str = env!("CARGO_PKG_VERSION");

#[derive(Debug, Deserialize)]
struct JsonRpcRequest {
    jsonrpc: String,
    id: Option<Value>,
    method: String,
    params: Option<Value>,
}

#[derive(Debug, Serialize)]
struct JsonRpcResponse {
    jsonrpc: String,
    id: Option<Value>,
    #[serde(skip_serializing_if = "Option::is_none")]
    result: Option<Value>,
    #[serde(skip_serializing_if = "Option::is_none")]
    error: Option<JsonRpcError>,
}

#[derive(Debug, Serialize)]
struct JsonRpcError {
    code: i32,
    message: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    data: Option<Value>,
}

#[derive(Debug, Serialize)]
struct Tool {
    name: String,
    description: String,
    #[serde(rename = "inputSchema")]
    input_schema: Value,
}

#[derive(Debug, Serialize)]
struct TextContent {
    #[serde(rename = "type")]
    content_type: String,
    text: String,
}

pub struct McpServer {
    config: Config,
    serial_connection: Arc<Mutex<SerialConnection>>,
}

impl McpServer {
    pub fn new(config: Config) -> Self {
        let serial_connection = Arc::new(Mutex::new(SerialConnection::new(config.clone())));
        Self {
            config,
            serial_connection,
        }
    }

    pub async fn run(&mut self) -> Result<()> {
        info!("Starting MCP2Serial server v{}", VERSION);

        // Connect to serial port
        {
            let mut conn = self.serial_connection.lock().unwrap();
            conn.connect()?;
        }

        // Setup stdio communication
        let stdin = tokio::io::stdin();
        let mut stdout = tokio::io::stdout();
        let mut reader = BufReader::new(stdin);
        let mut line = String::new();

        info!("MCP server ready, listening on stdio");

        loop {
            line.clear();
            match reader.read_line(&mut line).await {
                Ok(0) => {
                    info!("EOF received, shutting down");
                    break;
                }
                Ok(_) => {
                    let line = line.trim();
                    if line.is_empty() {
                        continue;
                    }

                    debug!("Received: {}", line);

                    let response = match serde_json::from_str::<JsonRpcRequest>(line) {
                        Ok(request) => self.handle_request(request).await,
                        Err(e) => {
                            error!("Failed to parse JSON-RPC request: {}", e);
                            JsonRpcResponse {
                                jsonrpc: "2.0".to_string(),
                                id: None,
                                result: None,
                                error: Some(JsonRpcError {
                                    code: -32700,
                                    message: "Parse error".to_string(),
                                    data: Some(json!({"error": e.to_string()})),
                                }),
                            }
                        }
                    };

                    let response_str = serde_json::to_string(&response).unwrap();
                    debug!("Sending: {}", response_str);

                    stdout.write_all(response_str.as_bytes()).await?;
                    stdout.write_all(b"\n").await?;
                    stdout.flush().await?;
                }
                Err(e) => {
                    error!("Error reading from stdin: {}", e);
                    break;
                }
            }
        }

        Ok(())
    }

    async fn handle_request(&self, request: JsonRpcRequest) -> JsonRpcResponse {
        let method = request.method.as_str();

        match method {
            "initialize" => self.handle_initialize(request.id),
            "tools/list" => self.handle_list_tools(request.id),
            "tools/call" => self.handle_call_tool(request.id, request.params).await,
            _ => JsonRpcResponse {
                jsonrpc: "2.0".to_string(),
                id: request.id,
                result: None,
                error: Some(JsonRpcError {
                    code: -32601,
                    message: format!("Method not found: {}", method),
                    data: None,
                }),
            },
        }
    }

    fn handle_initialize(&self, id: Option<Value>) -> JsonRpcResponse {
        info!("Handling initialize request");
        JsonRpcResponse {
            jsonrpc: "2.0".to_string(),
            id,
            result: Some(json!({
                "protocolVersion": "2024-11-05",
                "capabilities": {
                    "tools": {}
                },
                "serverInfo": {
                    "name": "mcp2serial-rs",
                    "version": VERSION
                }
            })),
            error: None,
        }
    }

    fn handle_list_tools(&self, id: Option<Value>) -> JsonRpcResponse {
        info!("Listing available tools");
        let mut tools = Vec::new();

        for (cmd_id, command) in &self.config.commands {
            let properties = extract_parameters(&command.command);
            let param_names: Vec<String> = properties.keys().cloned().collect();

            let tool = Tool {
                name: cmd_id.clone(),
                description: format!("Execute {} command", cmd_id),
                input_schema: json!({
                    "type": "object",
                    "properties": properties,
                    "required": param_names
                }),
            };
            tools.push(tool);
        }

        JsonRpcResponse {
            jsonrpc: "2.0".to_string(),
            id,
            result: Some(json!({
                "tools": tools
            })),
            error: None,
        }
    }

    async fn handle_call_tool(
        &self,
        id: Option<Value>,
        params: Option<Value>,
    ) -> JsonRpcResponse {
        let params = match params {
            Some(p) => p,
            None => {
                return JsonRpcResponse {
                    jsonrpc: "2.0".to_string(),
                    id,
                    result: None,
                    error: Some(JsonRpcError {
                        code: -32602,
                        message: "Invalid params".to_string(),
                        data: None,
                    }),
                };
            }
        };

        let name = match params.get("name").and_then(|n| n.as_str()) {
            Some(n) => n,
            None => {
                return JsonRpcResponse {
                    jsonrpc: "2.0".to_string(),
                    id,
                    result: None,
                    error: Some(JsonRpcError {
                        code: -32602,
                        message: "Missing 'name' parameter".to_string(),
                        data: None,
                    }),
                };
            }
        };

        let arguments: HashMap<String, String> = params
            .get("arguments")
            .and_then(|a| serde_json::from_value(a.clone()).ok())
            .unwrap_or_default();

        info!("Tool call received - Name: {}, Arguments: {:?}", name, arguments);

        // Get command
        let command = match self.config.commands.get(name) {
            Some(cmd) => cmd.clone(),
            None => {
                let error_msg = format!(
                    "[MCP2Serial v{}] Error: Unknown tool '{}'\n\
                    Please check:\n\
                    1. Tool name is correct\n\
                    2. Tool is configured in config.yaml",
                    VERSION, name
                );
                return JsonRpcResponse {
                    jsonrpc: "2.0".to_string(),
                    id,
                    result: Some(json!({
                        "content": [{
                            "type": "text",
                            "text": error_msg
                        }]
                    })),
                    error: None,
                };
            }
        };

        // Execute command
        let result = {
            let mut conn = self.serial_connection.lock().unwrap();
            conn.send_command(&command, &arguments)
        };

        match result {
            Ok(text) => {
                let content = if text.is_empty() {
                    vec![]
                } else {
                    vec![TextContent {
                        content_type: "text".to_string(),
                        text,
                    }]
                };

                JsonRpcResponse {
                    jsonrpc: "2.0".to_string(),
                    id,
                    result: Some(json!({
                        "content": content
                    })),
                    error: None,
                }
            }
            Err(e) => {
                let error_msg = format!(
                    "[MCP2Serial v{}] Error: {}\n\
                    Please check:\n\
                    1. Configuration is correct\n\
                    2. Device is functioning properly",
                    VERSION, e
                );
                JsonRpcResponse {
                    jsonrpc: "2.0".to_string(),
                    id,
                    result: Some(json!({
                        "content": [{
                            "type": "text",
                            "text": error_msg
                        }]
                    })),
                    error: None,
                }
            }
        }
    }
}

fn extract_parameters(command_template: &str) -> HashMap<String, Value> {
    let re = Regex::new(r"\{(\w+)\}").unwrap();
    let mut properties = HashMap::new();

    for cap in re.captures_iter(command_template) {
        if let Some(param_name) = cap.get(1) {
            properties.insert(
                param_name.as_str().to_string(),
                json!({"type": "string"}),
            );
        }
    }

    properties
}
