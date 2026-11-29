import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { AllowedLoopbackHost, MCPError, ResolvedMCPConnectionConfig } from "./mcp-client.js";

export const MAX_CONNECTION_JSON_BYTES = 4096;
export const MAX_TOKEN_FILE_BYTES = 512;
export const MIN_TOKEN_LENGTH = 32;
export const MAX_TOKEN_LENGTH = 256;

export function defaultDiscoveryDirectory(): string {
  return path.join(os.homedir(), "Library", "Application Support", "GlassGridYou");
}

function verifyOwnerAndPrivateMode(stat: fs.Stats, targetPath: string): void {
  const currentUid = typeof process.getuid === "function" ? process.getuid() : undefined;
  if (currentUid !== undefined && stat.uid !== currentUid) {
    throw new MCPError(
      `Refusing local discovery path owned by uid ${stat.uid}: ${targetPath}`,
      undefined,
      "insecure_discovery_owner"
    );
  }
  if ((stat.mode & 0o077) !== 0) {
    throw new MCPError(
      `Refusing local discovery path with non-private permissions (${(stat.mode & 0o777).toString(8)}): ${targetPath}`,
      undefined,
      "insecure_discovery_permissions"
    );
  }
}

function verifyPrivateDirectory(dirPath: string): void {
  let stat: fs.Stats;
  try {
    stat = fs.lstatSync(dirPath);
  } catch (err) {
    const code = (err as NodeJS.ErrnoException)?.code;
    if (code === "ENOENT") {
      throw new MCPError(
        "GlassGrid You local MCP discovery directory does not exist yet.",
        undefined,
        "discovery_unavailable"
      );
    }
    throw new MCPError(
      `Unable to inspect local MCP discovery directory: ${String(err)}`,
      undefined,
      "discovery_unavailable"
    );
  }

  if (stat.isSymbolicLink() || !stat.isDirectory()) {
    throw new MCPError(
      `Refusing symlink or non-directory local discovery path: ${dirPath}`,
      undefined,
      "insecure_discovery_path"
    );
  }
  verifyOwnerAndPrivateMode(stat, dirPath);
}

function readPrivateFileNoFollow(filePath: string, maxBytes: number): string {
  let lstat: fs.Stats;
  try {
    lstat = fs.lstatSync(filePath);
  } catch (err) {
    const code = (err as NodeJS.ErrnoException)?.code;
    if (code === "ENOENT") {
      throw new MCPError(
        `Missing GlassGrid You local MCP file: ${path.basename(filePath)}`,
        undefined,
        "discovery_unavailable"
      );
    }
    throw new MCPError(
      `Unable to inspect local MCP file ${path.basename(filePath)}: ${String(err)}`,
      undefined,
      "discovery_unavailable"
    );
  }

  if (lstat.isSymbolicLink() || !lstat.isFile()) {
    throw new MCPError(
      `Refusing symlink or non-regular file for local discovery: ${path.basename(filePath)}`,
      undefined,
      "insecure_discovery_path"
    );
  }
  verifyOwnerAndPrivateMode(lstat, filePath);

  if (lstat.size > maxBytes) {
    throw new MCPError(
      `Local discovery file ${path.basename(filePath)} exceeds ${maxBytes} bytes.`,
      undefined,
      "discovery_file_too_large"
    );
  }

  const fd = fs.openSync(filePath, fs.constants.O_RDONLY | fs.constants.O_NOFOLLOW);
  try {
    const fstat = fs.fstatSync(fd);
    if (!fstat.isFile()) {
      throw new MCPError(
        `Refusing non-regular file descriptor for ${path.basename(filePath)}.`,
        undefined,
        "insecure_discovery_path"
      );
    }
    verifyOwnerAndPrivateMode(fstat, filePath);

    if (fstat.size > maxBytes) {
      throw new MCPError(
        `Local discovery file ${path.basename(filePath)} exceeds ${maxBytes} bytes.`,
        undefined,
        "discovery_file_too_large"
      );
    }

    const buffer = Buffer.allocUnsafe(maxBytes + 1);
    let totalRead = 0;
    while (totalRead <= maxBytes) {
      const bytesRead = fs.readSync(fd, buffer, totalRead, buffer.length - totalRead, null);
      if (bytesRead === 0) {
        break;
      }
      totalRead += bytesRead;
    }

    if (totalRead > maxBytes) {
      throw new MCPError(
        `Local discovery file ${path.basename(filePath)} exceeds ${maxBytes} bytes.`,
        undefined,
        "discovery_file_too_large"
      );
    }

    return buffer.subarray(0, totalRead).toString("utf8");
  } finally {
    fs.closeSync(fd);
  }
}

export interface LocalConnectionMetadata {
  schemaVersion: number;
  host: AllowedLoopbackHost;
  port: number;
  enabled: boolean;
  updatedAt?: string;
}

export function readLocalConnectionMetadata(
  baseDir: string = defaultDiscoveryDirectory()
): LocalConnectionMetadata {
  verifyPrivateDirectory(baseDir);

  const connectionPath = path.join(baseDir, "http-connection.json");
  const raw = readPrivateFileNoFollow(connectionPath, MAX_CONNECTION_JSON_BYTES);

  let parsedUnknown: unknown;
  try {
    parsedUnknown = JSON.parse(raw);
  } catch {
    throw new MCPError("Malformed http-connection.json.", undefined, "invalid_connection_info");
  }

  if (!parsedUnknown || typeof parsedUnknown !== "object" || Array.isArray(parsedUnknown)) {
    throw new MCPError("Invalid http-connection.json object.", undefined, "invalid_connection_info");
  }

  const parsed = parsedUnknown as Record<string, unknown>;
  if (parsed["schemaVersion"] !== 1) {
    throw new MCPError(
      `Unsupported http-connection.json schemaVersion: ${String(parsed["schemaVersion"])}.`,
      undefined,
      "invalid_connection_info"
    );
  }

  if (typeof parsed["enabled"] !== "boolean") {
    throw new MCPError("Missing boolean enabled flag in http-connection.json.", undefined, "invalid_connection_info");
  }

  if (!parsed["enabled"]) {
    throw new MCPError(
      "Local HTTP MCP server is disabled in GlassGrid You Settings → AI & Automation.",
      undefined,
      "http_server_disabled"
    );
  }

  const hostRaw = typeof parsed["host"] === "string" ? parsed["host"].trim().toLowerCase() : "";
  if (hostRaw !== "127.0.0.1" && hostRaw !== "localhost") {
    throw new MCPError(
      `Refusing non-loopback host "${hostRaw}" in http-connection.json.`,
      undefined,
      "invalid_loopback_host"
    );
  }

  const port = parsed["port"];
  if (typeof port !== "number" || !Number.isInteger(port) || port < 1024 || port > 65535) {
    throw new MCPError(
      `Invalid port "${String(port)}" in http-connection.json.`,
      undefined,
      "invalid_port"
    );
  }

  return {
    schemaVersion: 1,
    host: hostRaw,
    port,
    enabled: true,
    updatedAt: typeof parsed["updatedAt"] === "string" ? parsed["updatedAt"] : undefined
  };
}

export function readLocalBearerToken(baseDir: string = defaultDiscoveryDirectory()): string {
  verifyPrivateDirectory(baseDir);

  const tokenPath = path.join(baseDir, "http-token");
  const raw = readPrivateFileNoFollow(tokenPath, MAX_TOKEN_FILE_BYTES);
  const token = raw.trim();

  if (token.length < MIN_TOKEN_LENGTH || token.length > MAX_TOKEN_LENGTH) {
    throw new MCPError(
      `Local http-token length (${token.length}) must be between ${MIN_TOKEN_LENGTH} and ${MAX_TOKEN_LENGTH} characters.`,
      401,
      "invalid_bearer_token"
    );
  }

  if (/[\s\u0000-\u001f\u007f]/.test(token)) {
    throw new MCPError(
      "Local http-token contains invalid whitespace or control characters.",
      401,
      "invalid_bearer_token"
    );
  }

  return token;
}

/**
 * Discovers the local GlassGrid You Streamable HTTP endpoint and Bearer token
 * from `~/Library/Application Support/GlassGridYou/` without spawning any OS process.
 */
export function discoverLocalMCPConnection(
  baseDir: string = defaultDiscoveryDirectory()
): ResolvedMCPConnectionConfig {
  const metadata = readLocalConnectionMetadata(baseDir);
  const bearerToken = readLocalBearerToken(baseDir);
  return {
    host: metadata.host,
    port: metadata.port,
    bearerToken
  };
}
