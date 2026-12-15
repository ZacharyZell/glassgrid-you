export const MCP_PROTOCOL_VERSION = "2025-06-18";
export const DEFAULT_MCP_HOST = "127.0.0.1";
export const DEFAULT_MCP_PORT = 41773;

export type AllowedLoopbackHost = "127.0.0.1" | "localhost";

export interface MCPConnectionConfig {
  host?: string;
  port?: number;
  bearerToken?: string;
}

export interface ResolvedMCPConnectionConfig {
  host: AllowedLoopbackHost;
  port: number;
  bearerToken: string;
}

export interface GlassGridMCPClientOptions {
  discoverConnection?: () => MCPConnectionConfig | Promise<MCPConnectionConfig>;
  onUnauthorizedRefresh?: () =>
    | MCPConnectionConfig
    | null
    | undefined
    | Promise<MCPConnectionConfig | null | undefined>;
}

export interface MCPToolCallOutcome {
  ok: boolean;
  message: string;
  structuredContent?: Record<string, unknown>;
}

export class MCPError extends Error {
  readonly statusCode?: number;
  readonly errorCode?: string;

  constructor(message: string, statusCode?: number, errorCode?: string) {
    super(message);
    this.name = "MCPError";
    this.statusCode = statusCode;
    this.errorCode = errorCode;
  }
}

/**
 * Strictly validates that the configured host is local loopback (`127.0.0.1` or `localhost`)
 * and builds the local Streamable HTTP `/mcp` endpoint URL.
 */
export function buildLoopbackMCPEndpoint(hostRaw?: string, portRaw?: number): string {
  const normalizedHost = (hostRaw ?? DEFAULT_MCP_HOST).trim().toLowerCase();
  if (normalizedHost !== "127.0.0.1" && normalizedHost !== "localhost") {
    throw new MCPError(
      `Refusing non-loopback MCP host "${normalizedHost}". Only 127.0.0.1 or localhost is permitted.`,
      undefined,
      "invalid_loopback_host"
    );
  }

  const port = portRaw ?? DEFAULT_MCP_PORT;
  if (!Number.isInteger(port) || port < 1024 || port > 65535) {
    throw new MCPError(
      `Invalid local MCP port "${String(port)}". Expected an integer between 1024 and 65535.`,
      undefined,
      "invalid_port"
    );
  }

  const parsed = new URL(`http://${normalizedHost}:${port}/mcp`);
  if (parsed.hostname !== "127.0.0.1" && parsed.hostname !== "localhost") {
    throw new MCPError("Resolved host failed loopback verification.", undefined, "invalid_loopback_host");
  }
  return parsed.toString();
}

function normalizeLoopbackHost(hostRaw?: string): AllowedLoopbackHost {
  const normalized = (hostRaw ?? DEFAULT_MCP_HOST).trim().toLowerCase();
  if (normalized !== "127.0.0.1" && normalized !== "localhost") {
    throw new MCPError(
      `Refusing non-loopback MCP host "${normalized}". Only 127.0.0.1 or localhost is permitted.`,
      undefined,
      "invalid_loopback_host"
    );
  }
  return normalized;
}

function normalizePort(portRaw?: number): number {
  const port = portRaw ?? DEFAULT_MCP_PORT;
  if (!Number.isInteger(port) || port < 1024 || port > 65535) {
    throw new MCPError(
      `Invalid local MCP port "${String(port)}". Expected an integer between 1024 and 65535.`,
      undefined,
      "invalid_port"
    );
  }
  return port;
}

function sleepMs(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

/**
 * Streamable HTTP (`2025-06-18`) MCP client strictly bound to `127.0.0.1` / `localhost`.
 * Performs `initialize` + `notifications/initialized` session handshake, caches `Mcp-Session-Id`,
 * re-initializes on `404` expired sessions, refreshes once on `401` when in auto-discovery mode,
 * and backs off on `429`.
 */
export class GlassGridMCPClient {
  private manualConfig: MCPConnectionConfig;
  private activeConfig: ResolvedMCPConnectionConfig | null = null;
  private readonly options: GlassGridMCPClientOptions;
  private sessionId: string | null = null;
  private requestCounter = 1;
  private initPromise: Promise<string> | null = null;

  constructor(config: MCPConnectionConfig = {}, options: GlassGridMCPClientOptions = {}) {
    this.manualConfig = { ...config };
    this.options = { ...options };
  }

  updateConfig(config: MCPConnectionConfig): void {
    const prevHost = this.manualConfig.host?.trim().toLowerCase() ?? "";
    const nextHost = config.host?.trim().toLowerCase() ?? "";
    const prevPort = this.manualConfig.port ?? null;
    const nextPort = config.port ?? null;
    const prevToken = (this.manualConfig.bearerToken ?? "").trim();
    const nextToken = (config.bearerToken ?? "").trim();

    const configChanged = prevHost !== nextHost || prevPort !== nextPort || prevToken !== nextToken;
    this.manualConfig = { ...config };
    if (configChanged) {
      this.activeConfig = null;
      this.sessionId = null;
      this.initPromise = null;
    }
  }

  private hasManualBearerToken(): boolean {
    return (this.manualConfig.bearerToken ?? "").trim().length > 0;
  }

  private hasManualHost(): boolean {
    return typeof this.manualConfig.host === "string" && this.manualConfig.host.trim().length > 0;
  }

  private hasManualPort(): boolean {
    return typeof this.manualConfig.port === "number" && Number.isInteger(this.manualConfig.port);
  }

  private async resolveEffectiveConfig(): Promise<ResolvedMCPConnectionConfig> {
    if (this.hasManualBearerToken()) {
      const resolved: ResolvedMCPConnectionConfig = {
        host: normalizeLoopbackHost(this.manualConfig.host),
        port: normalizePort(this.manualConfig.port),
        bearerToken: (this.manualConfig.bearerToken ?? "").trim()
      };
      buildLoopbackMCPEndpoint(resolved.host, resolved.port);
      this.activeConfig = resolved;
      return resolved;
    }

    if (this.activeConfig) {
      return this.activeConfig;
    }

    const resolver = this.options.discoverConnection ?? this.options.onUnauthorizedRefresh;
    if (!resolver) {
      throw new MCPError(
        "Missing Bearer token. Enable Local HTTP MCP in GlassGrid You → Settings → AI & Automation or enter a token in Stream Deck Property Inspector.",
        401,
        "missing_bearer_token"
      );
    }

    const discovered = await resolver();
    if (!discovered) {
      throw new MCPError(
        "Missing Bearer token. Enable Local HTTP MCP in GlassGrid You → Settings → AI & Automation or enter a token in Stream Deck Property Inspector.",
        401,
        "missing_bearer_token"
      );
    }
    const token = (discovered.bearerToken ?? "").trim();
    if (!token) {
      throw new MCPError(
        "Missing Bearer token. Enable Local HTTP MCP in GlassGrid You → Settings → AI & Automation or enter a token in Stream Deck Property Inspector.",
        401,
        "missing_bearer_token"
      );
    }

    const resolved: ResolvedMCPConnectionConfig = {
      host: normalizeLoopbackHost(this.hasManualHost() ? this.manualConfig.host : discovered.host),
      port: normalizePort(this.hasManualPort() ? this.manualConfig.port : discovered.port),
      bearerToken: token
    };
    buildLoopbackMCPEndpoint(resolved.host, resolved.port);
    this.activeConfig = resolved;
    return resolved;
  }

  private buildHeaders(effective: ResolvedMCPConnectionConfig, includeSession: boolean): Record<string, string> {
    const token = effective.bearerToken.trim();
    if (!token) {
      throw new MCPError(
        "Missing Bearer token. Configure it in Stream Deck Property Inspector or enable Local HTTP MCP in GlassGrid You.",
        401,
        "missing_bearer_token"
      );
    }
    const headers: Record<string, string> = {
      "Authorization": `Bearer ${token}`,
      "Content-Type": "application/json",
      "Accept": "application/json",
      "MCP-Protocol-Version": MCP_PROTOCOL_VERSION
    };
    if (includeSession && this.sessionId) {
      headers["Mcp-Session-Id"] = this.sessionId;
    }
    return headers;
  }

  private async postJSONRPC(
    effective: ResolvedMCPConnectionConfig,
    payload: Record<string, unknown>,
    includeSession: boolean,
    maxRateLimitRetries = 2
  ): Promise<{ status: number; sessionHeader: string | null; json: Record<string, unknown> | null }> {
    const endpoint = buildLoopbackMCPEndpoint(effective.host, effective.port);
    let attempt = 0;
    while (true) {
      const response = await fetch(endpoint, {
        method: "POST",
        headers: this.buildHeaders(effective, includeSession),
        body: JSON.stringify(payload)
      });

      if (response.status === 401) {
        this.sessionId = null;
        this.initPromise = null;
        throw new MCPError(
          "Unauthorized (401): Bearer token rejected by GlassGrid You.",
          401,
          "unauthorized"
        );
      }

      if (response.status === 429) {
        if (attempt >= maxRateLimitRetries) {
          throw new MCPError("Rate limited (429) by GlassGrid You MCP server.", 429, "rate_limited");
        }
        const retryAfterRaw = response.headers.get("retry-after");
        const retryAfterSec = retryAfterRaw ? Number.parseFloat(retryAfterRaw) : Number.NaN;
        const baseDelayMs = Number.isFinite(retryAfterSec) && retryAfterSec > 0
          ? Math.min(retryAfterSec * 1000, 5000)
          : Math.min(250 * Math.pow(2, attempt), 2000);
        const jitterMs = Math.floor(Math.random() * 100);
        attempt += 1;
        await sleepMs(baseDelayMs + jitterMs);
        continue;
      }

      const sessionHeader = response.headers.get("mcp-session-id");
      const text = await response.text();
      let json: Record<string, unknown> | null = null;
      if (text.trim().length > 0) {
        try {
          const parsed: unknown = JSON.parse(text);
          if (parsed && typeof parsed === "object" && !Array.isArray(parsed)) {
            json = parsed as Record<string, unknown>;
          }
        } catch {
          json = null;
        }
      }

      return { status: response.status, sessionHeader, json };
    }
  }

  private async ensureSessionWithConfig(effective: ResolvedMCPConnectionConfig): Promise<string> {
    if (this.sessionId) {
      return this.sessionId;
    }
    if (this.initPromise) {
      return this.initPromise;
    }

    this.initPromise = (async () => {
      try {
        const initId = this.requestCounter++;
        const initRes = await this.postJSONRPC(
          effective,
          {
            jsonrpc: "2.0",
            id: initId,
            method: "initialize",
            params: {
              protocolVersion: MCP_PROTOCOL_VERSION,
              capabilities: {},
              clientInfo: {
                name: "com.glassgridyou.streamdeck",
                version: "1.10.0"
              }
            }
          },
          false
        );

        if (initRes.status < 200 || initRes.status >= 300) {
          throw new MCPError(
            `MCP initialize failed with HTTP ${initRes.status}.`,
            initRes.status,
            "initialize_failed"
          );
        }

        const sid = initRes.sessionHeader?.trim();
        if (!sid) {
          throw new MCPError(
            "MCP server did not return an Mcp-Session-Id header.",
            initRes.status,
            "missing_session_id"
          );
        }
        this.sessionId = sid;

        await this.postJSONRPC(
          effective,
          {
            jsonrpc: "2.0",
            method: "notifications/initialized"
          },
          true
        );

        return sid;
      } finally {
        this.initPromise = null;
      }
    })();

    return this.initPromise;
  }

  async ensureSession(): Promise<string> {
    const effective = await this.resolveEffectiveConfig();
    return this.ensureSessionWithConfig(effective);
  }

  private async executeToolCall(
    effective: ResolvedMCPConnectionConfig,
    name: string,
    args: Record<string, unknown>
  ): Promise<MCPToolCallOutcome> {
    await this.ensureSessionWithConfig(effective);

    const makePayload = () => ({
      jsonrpc: "2.0",
      id: this.requestCounter++,
      method: "tools/call",
      params: {
        name,
        arguments: args
      }
    });

    let res = await this.postJSONRPC(effective, makePayload(), true);

    // 404 indicates an evicted or expired Mcp-Session-Id: re-initialize once and retry.
    if (res.status === 404) {
      this.sessionId = null;
      await this.ensureSessionWithConfig(effective);
      res = await this.postJSONRPC(effective, makePayload(), true);
    }

    if (res.status < 200 || res.status >= 300) {
      throw new MCPError(`MCP tools/call(${name}) failed with HTTP ${res.status}.`, res.status, "http_error");
    }

    const rpcError = res.json?.["error"];
    if (rpcError && typeof rpcError === "object") {
      const errObj = rpcError as Record<string, unknown>;
      throw new MCPError(String(errObj["message"] ?? "MCP JSON-RPC error"), res.status, "rpc_error");
    }

    const result = res.json?.["result"];
    if (result && typeof result === "object") {
      const resultObj = result as Record<string, unknown>;
      const structured = resultObj["structuredContent"] as Record<string, unknown> | undefined;
      const isError = resultObj["isError"] === true;
      const message = typeof structured?.["message"] === "string"
        ? structured["message"]
        : (isError ? `${name} failed` : `${name} ok`);

      if (isError) {
        const code = typeof structured?.["errorCode"] === "string" ? structured["errorCode"] : "tool_error";
        throw new MCPError(message, res.status, code);
      }

      return {
        ok: true,
        message,
        structuredContent: structured
      };
    }

    return { ok: true, message: `${name} ok` };
  }

  async callTool(name: string, args: Record<string, unknown> = {}): Promise<MCPToolCallOutcome> {
    let retriedAuth = false;

    while (true) {
      const effective = await this.resolveEffectiveConfig();
      try {
        return await this.executeToolCall(effective, name, args);
      } catch (err) {
        if (err instanceof MCPError && err.statusCode === 401 && err.errorCode === "unauthorized") {
          this.sessionId = null;
          this.initPromise = null;

          const isAutoDiscovery = !this.hasManualBearerToken();
          const refreshHook = this.options.onUnauthorizedRefresh;

          if (retriedAuth || !isAutoDiscovery || !refreshHook) {
            throw err;
          }

          const refreshed = await refreshHook();
          const refreshedToken = (refreshed?.bearerToken ?? "").trim();
          if (!refreshed || !refreshedToken) {
            throw err;
          }

          const refreshedHost = normalizeLoopbackHost(
            this.hasManualHost() ? this.manualConfig.host : (refreshed.host ?? effective.host)
          );
          const refreshedPort = normalizePort(
            this.hasManualPort() ? this.manualConfig.port : (refreshed.port ?? effective.port)
          );
          buildLoopbackMCPEndpoint(refreshedHost, refreshedPort);

          if (
            refreshedToken === effective.bearerToken &&
            refreshedPort === effective.port &&
            refreshedHost === effective.host
          ) {
            throw err;
          }

          this.activeConfig = {
            host: refreshedHost,
            port: refreshedPort,
            bearerToken: refreshedToken
          };
          retriedAuth = true;
          continue;
        }
        throw err;
      }
    }
  }
}
