import Darwin
import Foundation
import YouTubeMacCore

@main
enum GlassGridCLIMain {
    static func main() {
        signal(SIGPIPE, SIG_IGN)
        let rawArgs = Array(CommandLine.arguments.dropFirst())

        if rawArgs.isEmpty {
            if isatty(STDIN_FILENO) == 0 {
                runMCPLoop(noLaunch: false)
                return
            }
            printUsage()
            return
        }

        var noLaunch = false
        var jsonOutput = false
        var positional: [String] = []
        for arg in rawArgs {
            switch arg {
            case "--no-launch":
                noLaunch = true
            case "--json":
                jsonOutput = true
            case "-h", "--help", "help":
                printUsage()
                return
            default:
                positional.append(arg)
            }
        }

        guard let command = positional.first?.lowercased() else {
            if isatty(STDIN_FILENO) == 0 {
                runMCPLoop(noLaunch: noLaunch)
            } else {
                printUsage()
            }
            return
        }

        if command == "mcp" || command == "--mcp" {
            runMCPLoop(noLaunch: noLaunch)
            return
        }

        let client = AgentUnixSocketClient(noLaunch: noLaunch)
        if command == "backup" {
            let exitCode = runBackupCommand(
                args: Array(positional.dropFirst()),
                jsonOutput: jsonOutput,
                client: client
            )
            exit(exitCode)
        }

        let exitCode = runCLIAction(
            command: command,
            args: Array(positional.dropFirst()),
            jsonOutput: jsonOutput,
            client: client
        )
        exit(exitCode)
    }

    // MARK: - MCP Stdio Server Loop

    private static func runMCPLoop(noLaunch: Bool) {
        let handler = MCPProtocolHandler()
        let client = AgentUnixSocketClient(noLaunch: noLaunch)

        while let line = readLine(strippingNewline: true) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }

            let data = Data(trimmed.utf8)

            // Serve initialize / notifications / ping / tools/list / resources/list locally
            // without auto-launching the GUI app.
            if let localResult = handler.handleDiscoveryOnly(data) {
                switch localResult {
                case .noResponse:
                    break
                case .reply(let replyData):
                    writeLine(replyData)
                case .batchRejected:
                    break
                }
                continue
            }

            let request = AgentIPCRequest(
                kind: .mcpJSONRPC(payloadUTF8: trimmed, clientName: "mcp-stdio")
            )
            switch client.send(request) {
            case .success(let response):
                switch response.kind {
                case .mcpNoResponse:
                    break
                case .mcpReply(let payloadUTF8):
                    writeLine(Data(payloadUTF8.utf8))
                case .error(let code, let message):
                    writeJSONRPCError(requestData: data, code: -32000, message: "\(code): \(message)")
                default:
                    writeJSONRPCError(requestData: data, code: -32000, message: "Unexpected IPC response.")
                }
            case .failure(let error):
                writeToolOrProtocolError(requestData: data, message: error.message)
            }
        }
    }

    private static func writeLine(_ data: Data) {
        FileHandle.standardOutput.write(data)
        FileHandle.standardOutput.write(Data([0x0A]))
        fflush(stdout)
    }

    private static func writeToolOrProtocolError(requestData: Data, message: String) {
        if let parsed = try? JSONValue.decode(from: requestData),
           let obj = parsed.objectValue,
           let idVal = obj["id"],
           obj["method"]?.stringValue == "tools/call" {
            let structured = AgentCommandOutcome.failure(code: "app_unavailable", message: message).toJSONValue()
            let envelope: JSONValue = .object([
                "jsonrpc": .string("2.0"),
                "id": idVal,
                "result": .object([
                    "content": .array([
                        .object([
                            "type": .string("text"),
                            "text": .string(message)
                        ])
                    ]),
                    "structuredContent": structured,
                    "isError": .bool(true)
                ])
            ])
            if let encoded = try? envelope.encodedData(prettyPrinted: false) {
                writeLine(encoded)
                return
            }
        }
        writeJSONRPCError(requestData: requestData, code: -32000, message: message)
    }

    private static func writeJSONRPCError(requestData: Data, code: Int, message: String) {
        let parsedId: JSONValue
        if let parsed = try? JSONValue.decode(from: requestData),
           let obj = parsed.objectValue,
           let idVal = obj["id"] {
            parsedId = idVal
        } else {
            parsedId = .null
        }
        let envelope: JSONValue = .object([
            "jsonrpc": .string("2.0"),
            "id": parsedId,
            "error": .object([
                "code": .int(code),
                "message": .string(message)
            ])
        ])
        if let encoded = try? envelope.encodedData(prettyPrinted: false) {
            writeLine(encoded)
        }
    }

    // MARK: - Ergonomic Scriptable CLI Subcommands

    private struct CLIUsageError: Error {
        let message: String
        init(_ message: String) { self.message = message }
    }

    private static func runCLIAction(
        command: String,
        args: [String],
        jsonOutput: Bool,
        client: AgentUnixSocketClient
    ) -> Int32 {
        let mapped: Result<(tool: String, arguments: [String: JSONValue]), CLIUsageError>

        switch command {
        case "status":
            mapped = .success(("get_app_state", [:]))
        case "now-playing", "nowplaying":
            mapped = .success(("get_now_playing", [:]))
        case "tabs":
            mapped = .success(("list_tabs", [:]))
        case "play":
            mapped = .success(("playback_control", ["action": .string("play")]))
        case "pause":
            mapped = .success(("playback_control", ["action": .string("pause")]))
        case "toggle":
            mapped = .success(("playback_control", ["action": .string("toggle_play_pause")]))
        case "mute":
            mapped = .success(("playback_control", ["action": .string("mute")]))
        case "unmute":
            mapped = .success(("playback_control", ["action": .string("unmute")]))
        case "flip":
            mapped = .success(("flip_last_stream", [:]))
        case "playback":
            let sub = (args.first ?? "toggle").lowercased()
            switch sub {
            case "play", "pause", "mute", "unmute":
                mapped = .success(("playback_control", ["action": .string(sub)]))
            case "toggle":
                mapped = .success(("playback_control", ["action": .string("toggle_play_pause")]))
            case "flip":
                mapped = .success(("flip_last_stream", [:]))
            default:
                mapped = .failure(CLIUsageError("Usage: glassgrid playback <play|pause|toggle|mute|unmute|flip>"))
            }
        case "seek":
            if let first = args.first {
                if (first.hasPrefix("+") || first.hasPrefix("-")), let delta = Double(first), delta.isFinite {
                    mapped = .success(("seek_playback", ["delta_seconds": .double(delta)]))
                } else if let sec = Double(first), sec.isFinite, sec >= 0 {
                    mapped = .success(("seek_playback", ["seconds": .double(sec)]))
                } else {
                    mapped = .failure(CLIUsageError("Usage: glassgrid seek <seconds|+delta|-delta>"))
                }
            } else {
                mapped = .failure(CLIUsageError("Usage: glassgrid seek <seconds|+delta|-delta>"))
            }
        case "speed":
            if let first = args.first, let rate = Double(first), rate.isFinite {
                mapped = .success(("set_playback_speed", ["rate": .double(rate)]))
            } else {
                mapped = .failure(CLIUsageError("Usage: glassgrid speed <0.25..4.0>"))
            }
        case "search":
            let query = args.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            if query.isEmpty {
                mapped = .failure(CLIUsageError("Usage: glassgrid search <query>"))
            } else {
                mapped = .success(("search_youtube", ["query": .string(query), "new_tab": .bool(true)]))
            }
        case "open":
            if let url = args.first {
                mapped = .success(("open_url", ["url": .string(url), "new_tab": .bool(true)]))
            } else {
                mapped = .failure(CLIUsageError("Usage: glassgrid open <https-url>"))
            }
        case "service":
            if let id = args.first {
                mapped = .success(("open_service", ["service_id": .string(id.lowercased()), "new_tab": .bool(true)]))
            } else {
                mapped = .failure(CLIUsageError("Usage: glassgrid service <service-id>"))
            }
        case "multiview":
            let sub = (args.first ?? "toggle").lowercased()
            switch sub {
            case "enter", "exit", "toggle", "solo", "exit_solo", "cycle_layout", "mute_all":
                mapped = .success(("multiview_control", ["action": .string(sub)]))
            case "layout":
                let mode = args.dropFirst().first?.lowercased() ?? "auto"
                mapped = .success(("multiview_control", ["action": .string("set_layout"), "layout": .string(mode)]))
            case "audio":
                if let slotStr = args.dropFirst().first, let slot = Int(slotStr) {
                    mapped = .success(("multiview_control", ["action": .string("focus_audio"), "slot": .int(slot)]))
                } else {
                    mapped = .failure(CLIUsageError("Usage: glassgrid multiview audio <1..4>"))
                }
            case "add":
                if let target = args.dropFirst().first {
                    let lowerTarget = target.lowercased()
                    if lowerTarget.hasPrefix("http://") || lowerTarget.hasPrefix("https://") {
                        mapped = .success(("multiview_manage_tile", ["action": .string("add"), "url": .string(target)]))
                    } else {
                        mapped = .success(("multiview_manage_tile", ["action": .string("add"), "service_id": .string(lowerTarget)]))
                    }
                } else {
                    mapped = .failure(CLIUsageError("Usage: glassgrid multiview add <service-id|https-url>"))
                }
            case "remove":
                if let slotStr = args.dropFirst().first, let slot = Int(slotStr) {
                    mapped = .success(("multiview_manage_tile", ["action": .string("remove"), "slot": .int(slot)]))
                } else {
                    mapped = .failure(CLIUsageError("Usage: glassgrid multiview remove <1..4>"))
                }
            case "auto-focus", "auto_focus", "autofocus":
                let flag = args.dropFirst().first?.lowercased()
                switch flag {
                case nil, "toggle":
                    mapped = .success(("set_smart_audio_focus", [:]))
                case "on", "true", "1":
                    mapped = .success(("set_smart_audio_focus", ["enabled": .bool(true)]))
                case "off", "false", "0":
                    mapped = .success(("set_smart_audio_focus", ["enabled": .bool(false)]))
                default:
                    mapped = .failure(CLIUsageError("Usage: glassgrid multiview auto-focus [on|off|toggle]"))
                }
            case "watch-party", "watch_party", "watchparty":
                mapped = .success(("share_multiview_watch_party", [:]))
            case "ducking", "duck", "mix":
                let flag = args.dropFirst().first?.lowercased()
                switch flag {
                case nil, "toggle":
                    mapped = .success(("set_multiview_audio_ducking", [:]))
                case "on", "true":
                    mapped = .success(("set_multiview_audio_ducking", ["enabled": .bool(true)]))
                case "off", "false":
                    mapped = .success(("set_multiview_audio_ducking", ["enabled": .bool(false)]))
                case "reset":
                    mapped = .success(("set_multiview_audio_ducking", ["reset_custom_mix": .bool(true)]))
                default:
                    if let percent = Int(flag ?? ""),
                       (MultiviewAudioMixer.minDuckVolumePercent...MultiviewAudioMixer.maxDuckVolumePercent).contains(percent) {
                        mapped = .success(("set_multiview_audio_ducking", ["enabled": .bool(true), "volume_percent": .int(percent)]))
                    } else {
                        mapped = .failure(CLIUsageError("Usage: glassgrid multiview ducking [off|on|toggle|<5..60>|reset]"))
                    }
                }
            default:
                mapped = .failure(CLIUsageError("Unsupported multiview subcommand '\(sub)'."))
            }
        case "workspace":
            let sub = (args.first ?? "list").lowercased()
            switch sub {
            case "list":
                mapped = .success(("list_workspaces", [:]))
            case "save":
                let name = args.dropFirst().joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
                if name.isEmpty {
                    mapped = .failure(CLIUsageError("Usage: glassgrid workspace save <name>"))
                } else {
                    mapped = .success(("save_workspace", ["name": .string(name)]))
                }
            case "launch":
                let rest = Array(args.dropFirst())
                if rest.count == 1, let uuid = UUID(uuidString: rest[0]) {
                    mapped = .success(("launch_workspace", ["id": .string(uuid.uuidString)]))
                } else {
                    let name = rest.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
                    if name.isEmpty {
                        mapped = .failure(CLIUsageError("Usage: glassgrid workspace launch <name-or-id>"))
                    } else {
                        mapped = .success(("launch_workspace", ["name": .string(name)]))
                    }
                }
            default:
                mapped = .failure(CLIUsageError("Usage: glassgrid workspace <list|save <name>|launch <name-or-id>>"))
            }
        case "preset":
            let name = args.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            if name.isEmpty {
                mapped = .failure(CLIUsageError("Usage: glassgrid preset <name>"))
            } else {
                mapped = .success(("launch_multiview_preset", ["name": .string(name)]))
            }
        case "mini-player":
            let sub = (args.first ?? "toggle").lowercased()
            if ["compact", "standard", "large"].contains(sub) {
                mapped = .success(("mini_player_control", ["size_preset": .string(sub)]))
            } else if sub == "extralarge" || sub == "xl" {
                mapped = .success(("mini_player_control", ["size_preset": .string("extraLarge")]))
            } else {
                mapped = .success(("mini_player_control", ["action": .string(sub)]))
            }
        case "focus-mode":
            let arg = args.first?.lowercased()
            var toolArgs: [String: JSONValue] = [:]
            if arg == "on" || arg == "true" {
                toolArgs["enabled"] = .bool(true)
            } else if arg == "off" || arg == "false" {
                toolArgs["enabled"] = .bool(false)
            }
            mapped = .success(("set_focus_mode", toolArgs))
        case "appearance":
            let mode = (args.first ?? "toggle").lowercased()
            mapped = .success(("set_appearance", ["mode": .string(mode)]))
        case "sleep-timer":
            let opt = (args.first ?? "30m").lowercased()
            mapped = .success(("set_sleep_timer", ["option": .string(opt)]))
        case "transcript":
            let query = args.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            var toolArgs: [String: JSONValue] = [:]
            if !query.isEmpty {
                toolArgs["query"] = .string(query)
            }
            mapped = .success(("get_transcript", toolArgs))
        case "sync-all", "sync_all":
            mapped = .success(("sync_multiview_all", [:]))
        case "ghost-mode", "ghost_mode":
            if let arg = args.first?.lowercased() {
                if arg == "on" || arg == "true" {
                    mapped = .success(("toggle_ghost_mode", ["enabled": .bool(true)]))
                } else if arg == "off" || arg == "false" {
                    mapped = .success(("toggle_ghost_mode", ["enabled": .bool(false)]))
                } else if arg == "toggle" {
                    mapped = .success(("toggle_ghost_mode", [:]))
                } else {
                    mapped = .failure(CLIUsageError("Usage: glassgrid ghost-mode [on|off|toggle]"))
                }
            } else {
                mapped = .success(("toggle_ghost_mode", [:]))
            }
        case "bookmark":
            let note = args.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            var toolArgs: [String: JSONValue] = [:]
            if !note.isEmpty {
                toolArgs["note"] = .string(note)
            }
            mapped = .success(("add_bookmark", toolArgs))
        case "ab-loop", "ab_loop":
            let sub = (args.first ?? "toggle").lowercased()
            switch sub {
            case "set-a", "set_a", "a":
                mapped = .success(("ab_loop_control", ["action": .string("set_a")]))
            case "set-b", "set_b", "b":
                mapped = .success(("ab_loop_control", ["action": .string("set_b")]))
            case "toggle", "clear":
                mapped = .success(("ab_loop_control", ["action": .string(sub)]))
            case "set-range", "set_range", "range":
                if args.count >= 3,
                   let start = Double(args[1]), start.isFinite, start >= 0,
                   let end = Double(args[2]), end.isFinite, end >= 0 {
                    mapped = .success(("ab_loop_control", [
                        "action": .string("set_range"),
                        "start_seconds": .double(start),
                        "end_seconds": .double(end)
                    ]))
                } else {
                    mapped = .failure(CLIUsageError("Usage: glassgrid ab-loop set-range <start_seconds> <end_seconds>"))
                }
            default:
                mapped = .failure(CLIUsageError("Usage: glassgrid ab-loop <set-a|set-b|toggle|clear|set-range <start> <end>>"))
            }
        case "aspect":
            let mode = (args.first ?? "toggle").lowercased()
            if ["fit", "fill", "toggle"].contains(mode) {
                mapped = .success(("set_video_aspect", ["mode": .string(mode)]))
            } else {
                mapped = .failure(CLIUsageError("Usage: glassgrid aspect <fit|fill|toggle>"))
            }
        case "frame-step", "frame_step":
            let rawDir = (args.first ?? "forward").lowercased()
            let direction: String?
            switch rawDir {
            case "forward", "fwd", "+": direction = "forward"
            case "backward", "back", "-": direction = "backward"
            default: direction = nil
            }
            if let direction {
                var toolArgs: [String: JSONValue] = ["direction": .string(direction)]
                if let rawFPS = args.dropFirst().first {
                    if let fps = Double(rawFPS), fps.isFinite, fps >= 15, fps <= 120 {
                        toolArgs["fps"] = .double(fps)
                        mapped = .success(("step_frame", toolArgs))
                    } else {
                        mapped = .failure(CLIUsageError("Usage: glassgrid frame-step <forward|backward> [15..120]"))
                    }
                } else {
                    mapped = .success(("step_frame", toolArgs))
                }
            } else {
                mapped = .failure(CLIUsageError("Usage: glassgrid frame-step <forward|backward> [fps]"))
            }
        case "queue":
            let sub = (args.first ?? "list").lowercased()
            switch sub {
            case "list", "advance", "clear":
                mapped = .success(("manage_watch_queue", ["action": .string(sub)]))
            case "add", "play-next", "play_next":
                let actionName = (sub == "add") ? "add" : "play_next"
                if let url = args.dropFirst().first {
                    var toolArgs: [String: JSONValue] = ["action": .string(actionName), "url": .string(url)]
                    let title = args.dropFirst(2).joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
                    if !title.isEmpty {
                        toolArgs["title"] = .string(title)
                    }
                    mapped = .success(("manage_watch_queue", toolArgs))
                } else {
                    mapped = .failure(CLIUsageError("Usage: glassgrid queue \(sub) <https-url> [title...]"))
                }
            case "remove":
                if let itemID = args.dropFirst().first, !itemID.isEmpty {
                    mapped = .success(("manage_watch_queue", ["action": .string("remove"), "item_id": .string(itemID)]))
                } else {
                    mapped = .failure(CLIUsageError("Usage: glassgrid queue remove <item-id>"))
                }
            default:
                mapped = .failure(CLIUsageError("Usage: glassgrid queue <list|add|play-next|advance|remove|clear>"))
            }
        case "notes":
            let sub = (args.first ?? "get").lowercased()
            switch sub {
            case "get", "clear":
                var toolArgs: [String: JSONValue] = ["action": .string(sub)]
                if let videoID = args.dropFirst().first, !videoID.isEmpty {
                    toolArgs["video_id"] = .string(videoID)
                }
                mapped = .success(("manage_video_notes", toolArgs))
            case "set", "append":
                let text = args.dropFirst().joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty {
                    mapped = .success(("manage_video_notes", ["action": .string(sub), "markdown": .string(text)]))
                } else {
                    mapped = .failure(CLIUsageError("Usage: glassgrid notes \(sub) <markdown...>"))
                }
            case "export", "export-markdown", "export_markdown":
                var toolArgs: [String: JSONValue] = ["action": .string("export_markdown")]
                if let videoID = args.dropFirst().first, !videoID.isEmpty {
                    toolArgs["video_id"] = .string(videoID)
                }
                mapped = .success(("manage_video_notes", toolArgs))
            default:
                mapped = .failure(CLIUsageError("Usage: glassgrid notes <get|set|append|clear|export>"))
            }
        case "profile":
            mapped = parseProfileCLI(args: args)
        case "livepulse":
            mapped = parseLivePulseCLI(args: args)
        case "chat":
            let flag = args.first?.lowercased()
            switch flag {
            case nil, "toggle":
                mapped = .success(("toggle_live_chat", [:]))
            case "on", "true", "show", "open":
                mapped = .success(("toggle_live_chat", ["enabled": .bool(true)]))
            case "off", "false", "hide", "close":
                mapped = .success(("toggle_live_chat", ["enabled": .bool(false)]))
            default:
                mapped = .failure(CLIUsageError("Usage: glassgrid chat [on|off|toggle]"))
            }
        default:
            mapped = .failure(CLIUsageError("Unknown command '\(command)'. Run 'glassgrid --help' for usage."))
        }

        switch mapped {
        case .failure(let usageError):
            fputs("Error: \(usageError.message)\n", stderr)
            return 2
        case .success(let (tool, arguments)):
            let req = AgentIPCRequest(
                kind: .toolCall(toolName: tool, arguments: arguments, source: .cli, clientName: "glassgrid-cli")
            )
            switch client.send(req) {
            case .failure(let error):
                if jsonOutput {
                    print(AgentCommandOutcome.failure(code: "client_error", message: error.message).toJSONValue().encodedString(prettyPrinted: true))
                } else {
                    fputs("Error: \(error.message)\n", stderr)
                }
                return 1
            case .success(let response):
                switch response.kind {
                case .commandOutcome(let outcome):
                    if jsonOutput {
                        print(outcome.toJSONValue().encodedString(prettyPrinted: true))
                    } else if outcome.ok {
                        if command == "transcript",
                           let cues = outcome.data?.objectValue?["cues"]?.arrayValue,
                           !cues.isEmpty {
                            for cue in cues {
                                let ts = cue.objectValue?["timestamp"]?.stringValue ?? "0:00"
                                let text = cue.objectValue?["text"]?.stringValue ?? ""
                                print("[\(ts)] \(text)")
                            }
                        } else if tool == "share_multiview_watch_party",
                                  let url = outcome.data?.objectValue?["url"]?.stringValue {
                            print(url)
                        } else if tool == "list_workspaces",
                                  let workspaces = outcome.data?.objectValue?["workspaces"]?.arrayValue,
                                  !workspaces.isEmpty {
                            for ws in workspaces {
                                let name = ws.objectValue?["name"]?.stringValue ?? "Workspace"
                                let winCount = ws.objectValue?["windowCount"]?.intValue ?? 0
                                let streamCount = ws.objectValue?["streamCount"]?.intValue ?? 0
                                let id = ws.objectValue?["id"]?.stringValue ?? ""
                                print("\(name) (\(winCount)W · \(streamCount) streams) [\(id)]")
                            }
                        } else if tool == "list_profiles",
                                  let profiles = outcome.data?.objectValue?["profiles"]?.arrayValue,
                                  !profiles.isEmpty {
                            for profile in profiles {
                                let name = profile.objectValue?["name"]?.stringValue ?? "Profile"
                                let isDefault = profile.objectValue?["isDefault"]?.boolValue ?? false
                                let windowCount = profile.objectValue?["openWindowCount"]?.intValue ?? 0
                                let id = profile.objectValue?["id"]?.stringValue ?? ""
                                let badge = isDefault ? "Default" : "Custom"
                                print("\(name) [\(badge)] · \(windowCount)W [\(id)]")
                            }
                        } else if tool == "list_game_reminders",
                                  let reminders = outcome.data?.objectValue?["reminders"]?.arrayValue,
                                  !reminders.isEmpty {
                            for reminder in reminders {
                                let matchup = reminder.objectValue?["matchup"]?.stringValue ?? "Game"
                                let league = (reminder.objectValue?["league"]?.stringValue ?? "").uppercased()
                                let mode = reminder.objectValue?["mode"]?.stringValue ?? "notify_only"
                                let gameID = reminder.objectValue?["gameID"]?.stringValue ?? ""
                                let startTime = reminder.objectValue?["startTime"]?.stringValue ?? ""
                                print("[\(league)] \(matchup) (\(mode)) · \(startTime) [\(gameID)]")
                            }
                        } else {
                            print(outcome.message)
                        }
                    } else {
                        fputs("Error (\(outcome.errorCode ?? "failed")): \(outcome.message)\n", stderr)
                    }
                    return outcome.ok ? 0 : 1
                case .error(let code, let message):
                    if jsonOutput {
                        print(AgentCommandOutcome.failure(code: code, message: message).toJSONValue().encodedString(prettyPrinted: true))
                    } else {
                        fputs("Error (\(code)): \(message)\n", stderr)
                    }
                    return 1
                default:
                    fputs("Error: Unexpected IPC response.\n", stderr)
                    return 1
                }
            }
        }
    }

    private static func printUsage() {
        print("""
        GlassGrid You CLI & MCP Server

        USAGE:
          glassgrid mcp [--no-launch]              Run Model Context Protocol server over stdio
          glassgrid <command> [args] [--json]      Execute an automation command

        COMMANDS:
          status                                   Show window, appearance, Multiview, and audio status
          now-playing                              Show current video, chapters, and description
          tabs                                     List open tabs across windows
          play | pause | toggle | mute | unmute    Control playback
          playback <play|pause|toggle|mute|unmute|flip>
          flip                                     Flip immediately to previous stream (⌘J)
          seek <seconds|+delta|-delta>             Seek active video
          speed <0.25..4.0>                        Set playback speed
          search <query>                           Search YouTube
          open <https-url>                         Open validated HTTPS URL
          service <id>                             Open streaming service (youtube, yttv, twitch, primevideo, crunchyroll, ...)
          multiview <enter|exit|toggle|layout|audio|solo|add|remove|auto-focus|ducking|watch-party>
          workspace <list|save <name>|launch <name-or-id>>
          preset <name>                            Launch saved Multiview preset
          mini-player <enter|exit|toggle|compact|standard|large|extraLarge>  Control floating Mini-Player or grid size
          focus-mode [on|off|toggle]               Control Focus Mode
          appearance <system|light|dark|toggle>    Set Day / Night appearance
          sleep-timer <15m|30m|45m|60m|end_of_video|off>
          transcript [query]                       Extract on-demand video captions (optionally filtered)
          sync-all                                 Sync all Multiview streams to live edge or primary
          ghost-mode [on|off|toggle]               Toggle Floating Mini-Player click-through Ghost Mode
          bookmark [note...]                       Save a timestamped bookmark for the active video
          ab-loop <set-a|set-b|toggle|clear|set-range>
          aspect <fit|fill|toggle>                 Toggle Aspect Fit / Aspect Fill on non-DRM video
          frame-step <forward|backward> [fps]      Step one frame forward or backward on non-DRM VOD
          queue <list|add|play-next|advance|remove|clear>
          notes <get|set|append|clear|export>      Manage per-video Markdown study notes
          profile <list|open <name-or-id> [--url <https-url>]>
                                                   List streaming profiles or open an isolated profile window
          livepulse remind <list [--all]|set <game_id> [...]|remove <game_id>|clear>
                                                   Manage Live Pulse pregame notifications and Auto-Tune rules
          chat [on|off|toggle]                     Show or hide Companion Live Chat drawer (⌘⌥U)
          backup <export <path>|inspect <path>>    Export or inspect a zero-secret .glassgrid sync bundle

        OPTIONS:
          --json                                   Print structured JSON output
          --no-launch                              Do not auto-launch GlassGrid You if closed
          -h, --help                               Show this help
        """)
    }

    // MARK: - v1.8.0 CLI Parsers (Profiles & Live Pulse Reminders)

    private static func parseProfileCLI(
        args: [String]
    ) -> Result<(tool: String, arguments: [String: JSONValue]), CLIUsageError> {
        let sub = (args.first ?? "list").lowercased()
        switch sub {
        case "list":
            return .success(("list_profiles", [:]))
        case "open":
            var rest = Array(args.dropFirst())
            var targetURL: String?
            var nameParts: [String] = []
            var idx = 0
            while idx < rest.count {
                let token = rest[idx]
                if token == "--url" {
                    guard idx + 1 < rest.count else {
                        return .failure(CLIUsageError("Usage: glassgrid profile open <name-or-id> [--url <https-url>]"))
                    }
                    targetURL = rest[idx + 1]
                    idx += 2
                } else if token.hasPrefix("--url=") {
                    targetURL = String(token.dropFirst("--url=".count))
                    idx += 1
                } else {
                    nameParts.append(token)
                    idx += 1
                }
            }
            rest = nameParts
            let target = rest.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !target.isEmpty else {
                return .failure(CLIUsageError("Usage: glassgrid profile open <name-or-id> [--url <https-url>]"))
            }
            var toolArgs: [String: JSONValue] = [:]
            if rest.count == 1, let uuid = UUID(uuidString: rest[0]) {
                toolArgs["profile_id"] = .string(uuid.uuidString)
            } else {
                toolArgs["name"] = .string(target)
            }
            if let targetURL, !targetURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                toolArgs["url"] = .string(targetURL.trimmingCharacters(in: .whitespacesAndNewlines))
            }
            return .success(("open_window_with_profile", toolArgs))
        default:
            return .failure(CLIUsageError("Usage: glassgrid profile <list|open <name-or-id> [--url <https-url>]>"))
        }
    }

    private static func parseLivePulseCLI(
        args: [String]
    ) -> Result<(tool: String, arguments: [String: JSONValue]), CLIUsageError> {
        guard let topic = args.first?.lowercased(), topic == "remind" || topic == "reminder" || topic == "reminders" else {
            return .failure(CLIUsageError("Usage: glassgrid livepulse remind <list [--all]|set <game_id> [...]|remove <game_id>|clear>"))
        }
        let subArgs = Array(args.dropFirst())
        let sub = (subArgs.first ?? "list").lowercased()
        switch sub {
        case "list":
            let includeFired = subArgs.dropFirst().contains("--all")
            var toolArgs: [String: JSONValue] = [:]
            if includeFired {
                toolArgs["include_fired"] = .bool(true)
            }
            return .success(("list_game_reminders", toolArgs))
        case "clear":
            return .success(("set_game_reminder", ["action": .string("clear")]))
        case "remove":
            guard let gameID = subArgs.dropFirst().first?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !gameID.isEmpty else {
                return .failure(CLIUsageError("Usage: glassgrid livepulse remind remove <game_id>"))
            }
            return .success(("set_game_reminder", ["action": .string("remove"), "game_id": .string(gameID)]))
        case "set":
            let rest = Array(subArgs.dropFirst())
            guard let gameID = rest.first?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !gameID.isEmpty,
                  !gameID.hasPrefix("--") else {
                return .failure(CLIUsageError("Usage: glassgrid livepulse remind set <game_id> [--league <league>] [--matchup <text>] [--start <iso8601>] [--auto-tune] [--service <id>] [--url <https-url>] [--lead <sec>]"))
            }
            var toolArgs: [String: JSONValue] = [
                "action": .string("set"),
                "game_id": .string(gameID)
            ]
            var idx = 1
            while idx < rest.count {
                let flag = rest[idx]
                switch flag {
                case "--auto-tune", "--auto_tune", "--autotune":
                    toolArgs["mode"] = .string("auto_tune")
                    idx += 1
                case "--notify-only", "--notify_only", "--notify":
                    toolArgs["mode"] = .string("notify_only")
                    idx += 1
                case "--league":
                    guard idx + 1 < rest.count else {
                        return .failure(CLIUsageError("--league requires a value (e.g. nfl, nba, mlb, nhl)."))
                    }
                    toolArgs["league"] = .string(rest[idx + 1].lowercased())
                    idx += 2
                case "--matchup":
                    guard idx + 1 < rest.count else {
                        return .failure(CLIUsageError("--matchup requires a value."))
                    }
                    toolArgs["matchup"] = .string(rest[idx + 1])
                    idx += 2
                case "--start":
                    guard idx + 1 < rest.count else {
                        return .failure(CLIUsageError("--start requires an ISO-8601 timestamp."))
                    }
                    toolArgs["start_time"] = .string(rest[idx + 1])
                    idx += 2
                case "--service":
                    guard idx + 1 < rest.count else {
                        return .failure(CLIUsageError("--service requires a streaming service ID."))
                    }
                    toolArgs["service_id"] = .string(rest[idx + 1].lowercased())
                    idx += 2
                case "--url":
                    guard idx + 1 < rest.count else {
                        return .failure(CLIUsageError("--url requires an HTTPS URL."))
                    }
                    toolArgs["stream_url"] = .string(rest[idx + 1])
                    idx += 2
                case "--lead":
                    guard idx + 1 < rest.count,
                          let lead = Int(rest[idx + 1]),
                          (0...1800).contains(lead) else {
                        return .failure(CLIUsageError("--lead requires an integer between 0 and 1800 seconds."))
                    }
                    toolArgs["lead_time_seconds"] = .int(lead)
                    idx += 2
                default:
                    return .failure(CLIUsageError("Unknown option '\(flag)' for livepulse remind set."))
                }
            }
            return .success(("set_game_reminder", toolArgs))
        default:
            return .failure(CLIUsageError("Usage: glassgrid livepulse remind <list [--all]|set <game_id> [...]|remove <game_id>|clear>"))
        }
    }

    // MARK: - Backup & Sync Bundle (.glassgrid)

    private static func runBackupCommand(
        args: [String],
        jsonOutput: Bool,
        client: AgentUnixSocketClient
    ) -> Int32 {
        guard let sub = args.first?.lowercased() else {
            return printBackupError(
                code: "usage_error",
                message: "Usage: glassgrid backup <export <path>|inspect <path>>",
                jsonOutput: jsonOutput,
                exitCode: 2
            )
        }

        switch sub {
        case "inspect":
            guard args.count == 2, !args[1].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return printBackupError(
                    code: "usage_error",
                    message: "Usage: glassgrid backup inspect <path.glassgrid>",
                    jsonOutput: jsonOutput,
                    exitCode: 2
                )
            }
            return runBackupInspect(rawPath: args[1], jsonOutput: jsonOutput)

        case "export":
            guard args.count == 2, !args[1].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return printBackupError(
                    code: "usage_error",
                    message: "Usage: glassgrid backup export <path.glassgrid>",
                    jsonOutput: jsonOutput,
                    exitCode: 2
                )
            }
            return runBackupExport(rawPath: args[1], jsonOutput: jsonOutput, client: client)

        default:
            return printBackupError(
                code: "usage_error",
                message: "Usage: glassgrid backup <export <path>|inspect <path>>",
                jsonOutput: jsonOutput,
                exitCode: 2
            )
        }
    }

    private static func runBackupInspect(rawPath: String, jsonOutput: Bool) -> Int32 {
        let targetPath = resolvedLocalPath(rawPath)
        var lst = stat()
        guard lstat(targetPath, &lst) == 0 else {
            let reason = String(cString: strerror(errno))
            return printBackupError(
                code: "file_not_found",
                message: "Cannot stat '\(targetPath)': \(reason)",
                jsonOutput: jsonOutput
            )
        }
        let fileType = lst.st_mode & S_IFMT
        if fileType == S_IFLNK {
            return printBackupError(
                code: "symlink_refused",
                message: "Refusing to inspect symlink target: \(targetPath)",
                jsonOutput: jsonOutput
            )
        }
        guard fileType == S_IFREG else {
            return printBackupError(
                code: "not_regular_file",
                message: "Target is not a regular file: \(targetPath)",
                jsonOutput: jsonOutput
            )
        }
        guard lst.st_size > 0 else {
            return printBackupError(
                code: "empty_payload",
                message: GlassGridSyncBundleError.emptyPayload.localizedDescription,
                jsonOutput: jsonOutput
            )
        }
        guard lst.st_size <= Int64(GlassGridSyncBundleCodec.maxPayloadBytes) else {
            return printBackupError(
                code: "payload_too_large",
                message: GlassGridSyncBundleError.payloadTooLarge(
                    bytes: Int(min(lst.st_size, Int64(Int.max))),
                    limit: GlassGridSyncBundleCodec.maxPayloadBytes
                ).localizedDescription,
                jsonOutput: jsonOutput
            )
        }

        let fd = open(targetPath, O_RDONLY | O_NOFOLLOW)
        guard fd >= 0 else {
            let reason = String(cString: strerror(errno))
            return printBackupError(
                code: "open_failed",
                message: "Cannot open '\(targetPath)': \(reason)",
                jsonOutput: jsonOutput
            )
        }
        defer { close(fd) }

        var fst = stat()
        guard fstat(fd, &fst) == 0 else {
            let reason = String(cString: strerror(errno))
            return printBackupError(
                code: "stat_failed",
                message: "Cannot verify file descriptor for '\(targetPath)': \(reason)",
                jsonOutput: jsonOutput
            )
        }
        guard (fst.st_mode & S_IFMT) == S_IFREG else {
            return printBackupError(
                code: "not_regular_file",
                message: "Target is not a regular file: \(targetPath)",
                jsonOutput: jsonOutput
            )
        }
        guard fst.st_size > 0 && fst.st_size <= Int64(GlassGridSyncBundleCodec.maxPayloadBytes) else {
            return printBackupError(
                code: "payload_too_large",
                message: "Sync bundle size (\(fst.st_size) bytes) must be between 1 and \(GlassGridSyncBundleCodec.maxPayloadBytes) bytes.",
                jsonOutput: jsonOutput
            )
        }

        let maxRead = GlassGridSyncBundleCodec.maxPayloadBytes + 1
        var data = Data()
        data.reserveCapacity(Int(fst.st_size))
        var chunk = [UInt8](repeating: 0, count: 65_536)
        while data.count < maxRead {
            let remaining = maxRead - data.count
            let toRead = min(chunk.count, remaining)
            let bytesRead = chunk.withUnsafeMutableBytes { buf in
                Darwin.read(fd, buf.baseAddress, toRead)
            }
            if bytesRead < 0 {
                if errno == EINTR { continue }
                let reason = String(cString: strerror(errno))
                return printBackupError(
                    code: "read_failed",
                    message: "Failed reading '\(targetPath)': \(reason)",
                    jsonOutput: jsonOutput
                )
            }
            if bytesRead == 0 {
                break
            }
            data.append(chunk, count: bytesRead)
        }

        let bundle: GlassGridSyncBundle
        do {
            bundle = try GlassGridSyncBundleCodec.decode(from: data, tier: .fullControl)
        } catch {
            return printBackupError(
                code: "invalid_bundle",
                message: error.localizedDescription,
                jsonOutput: jsonOutput
            )
        }

        let counts = bundle.counts
        let formatter = ISO8601DateFormatter()
        let exportedAtISO = formatter.string(from: bundle.exportedAt)

        if jsonOutput {
            let dataPayload: JSONValue = .object([
                "path": .string(targetPath),
                "byteCount": .int(data.count),
                "schemaVersion": .int(bundle.schemaVersion),
                "appVersion": .string(bundle.appVersion),
                "exportedAt": .string(exportedAtISO),
                "zeroSecretsVerified": .bool(true),
                "counts": .object([
                    "savedWorkspaces": .int(counts.savedWorkspaces),
                    "multiviewPresets": .int(counts.multiviewPresets),
                    "bookmarks": .int(counts.bookmarks),
                    "pinnedFolders": .int(counts.pinnedFolders),
                    "pinnedChannels": .int(counts.pinnedChannels),
                    "enabledServices": .int(counts.enabledServices)
                ])
            ])
            print(AgentCommandOutcome.success("Valid .glassgrid sync bundle.", data: dataPayload).toJSONValue().encodedString(prettyPrinted: true))
        } else {
            print("""
            Valid .glassgrid Sync Bundle: \(targetPath)
              Schema: v\(bundle.schemaVersion) · App: \(bundle.appVersion) · Exported: \(exportedAtISO) · Size: \(data.count) bytes
              Workspaces: \(counts.savedWorkspaces) · Multiview Presets: \(counts.multiviewPresets) · Bookmarks: \(counts.bookmarks)
              Pinned Folders: \(counts.pinnedFolders) · Pinned Channels: \(counts.pinnedChannels) · Enabled Services: \(counts.enabledServices)
              Zero-secret boundary verified (no tokens, cookies, or automation flags).
            """)
        }
        return 0
    }

    private static func runBackupExport(
        rawPath: String,
        jsonOutput: Bool,
        client: AgentUnixSocketClient
    ) -> Int32 {
        let targetPath = resolvedLocalPath(rawPath)
        if let pathError = validateExportTargetPath(targetPath) {
            return printBackupError(code: pathError.code, message: pathError.message, jsonOutput: jsonOutput)
        }

        let req = AgentIPCRequest(
            kind: .toolCall(toolName: "export_sync_bundle", arguments: [:], source: .cli, clientName: "glassgrid-cli")
        )
        let bundleData: Data
        let bundle: GlassGridSyncBundle
        switch client.send(req) {
        case .failure(let error):
            return printBackupError(code: "client_error", message: error.message, jsonOutput: jsonOutput)
        case .success(let response):
            switch response.kind {
            case .commandOutcome(let outcome):
                guard outcome.ok else {
                    return printBackupError(
                        code: outcome.errorCode ?? "export_failed",
                        message: outcome.message,
                        jsonOutput: jsonOutput
                    )
                }
                guard let bundleJSON = outcome.data?.objectValue?["bundleJSON"]?.stringValue,
                      !bundleJSON.isEmpty else {
                    return printBackupError(
                        code: "invalid_response",
                        message: "App did not return bundleJSON payload.",
                        jsonOutput: jsonOutput
                    )
                }
                do {
                    let rawData = Data(bundleJSON.utf8)
                    bundle = try GlassGridSyncBundleCodec.decode(from: rawData, tier: .fullControl)
                    bundleData = try GlassGridSyncBundleCodec.encode(bundle)
                } catch {
                    return printBackupError(
                        code: "invalid_bundle",
                        message: error.localizedDescription,
                        jsonOutput: jsonOutput
                    )
                }
            case .error(let code, let message):
                return printBackupError(code: code, message: message, jsonOutput: jsonOutput)
            default:
                return printBackupError(
                    code: "unexpected_response",
                    message: "Unexpected IPC response.",
                    jsonOutput: jsonOutput
                )
            }
        }

        if let pathError = validateExportTargetPath(targetPath) {
            return printBackupError(code: pathError.code, message: pathError.message, jsonOutput: jsonOutput)
        }

        let targetURL = URL(fileURLWithPath: targetPath)
        let parentDir = targetURL.deletingLastPathComponent().path
        let tempPath = (parentDir as NSString).appendingPathComponent(".glassgrid-export-\(UUID().uuidString).tmp")

        let fd = open(tempPath, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0o644)
        guard fd >= 0 else {
            let reason = String(cString: strerror(errno))
            return printBackupError(
                code: "write_failed",
                message: "Cannot create temporary file in '\(parentDir)': \(reason)",
                jsonOutput: jsonOutput
            )
        }

        var writeSucceeded = false
        defer {
            if !writeSucceeded {
                unlink(tempPath)
            }
        }

        let bytesWritten: Bool = bundleData.withUnsafeBytes { rawBuf in
            guard let base = rawBuf.baseAddress else { return false }
            var offset = 0
            while offset < bundleData.count {
                let n = Darwin.write(fd, base.advanced(by: offset), bundleData.count - offset)
                if n < 0 {
                    if errno == EINTR { continue }
                    return false
                }
                offset += n
            }
            return true
        }
        guard bytesWritten else {
            let reason = String(cString: strerror(errno))
            close(fd)
            return printBackupError(
                code: "write_failed",
                message: "Failed writing sync bundle: \(reason)",
                jsonOutput: jsonOutput
            )
        }
        _ = fsync(fd)
        close(fd)

        if let pathError = validateExportTargetPath(targetPath) {
            return printBackupError(code: pathError.code, message: pathError.message, jsonOutput: jsonOutput)
        }
        guard rename(tempPath, targetPath) == 0 else {
            let reason = String(cString: strerror(errno))
            return printBackupError(
                code: "rename_failed",
                message: "Failed finalizing '\(targetPath)': \(reason)",
                jsonOutput: jsonOutput
            )
        }
        writeSucceeded = true

        let counts = bundle.counts
        if jsonOutput {
            let payload: JSONValue = .object([
                "path": .string(targetPath),
                "byteCount": .int(bundleData.count),
                "counts": .object([
                    "savedWorkspaces": .int(counts.savedWorkspaces),
                    "multiviewPresets": .int(counts.multiviewPresets),
                    "bookmarks": .int(counts.bookmarks),
                    "pinnedFolders": .int(counts.pinnedFolders),
                    "pinnedChannels": .int(counts.pinnedChannels),
                    "enabledServices": .int(counts.enabledServices)
                ])
            ])
            print(AgentCommandOutcome.success("Exported .glassgrid sync bundle.", data: payload).toJSONValue().encodedString(prettyPrinted: true))
        } else {
            print("Exported zero-secret .glassgrid sync bundle (\(bundleData.count) bytes) to \(targetPath)")
        }
        return 0
    }

    private static func validateExportTargetPath(_ targetPath: String) -> (code: String, message: String)? {
        var lst = stat()
        if lstat(targetPath, &lst) == 0 {
            let fileType = lst.st_mode & S_IFMT
            if fileType == S_IFLNK {
                return ("symlink_refused", "Refusing to overwrite symlink target: \(targetPath)")
            }
            if fileType != S_IFREG {
                return ("not_regular_file", "Export target exists and is not a regular file: \(targetPath)")
            }
        }
        let parentDir = URL(fileURLWithPath: targetPath).deletingLastPathComponent().path
        var parentSt = stat()
        guard stat(parentDir, &parentSt) == 0, (parentSt.st_mode & S_IFMT) == S_IFDIR else {
            return ("missing_parent_directory", "Parent directory does not exist: \(parentDir)")
        }
        return nil
    }

    private static func resolvedLocalPath(_ rawPath: String) -> String {
        let expanded = (rawPath as NSString).expandingTildeInPath
        return URL(fileURLWithPath: expanded).path
    }

    private static func printBackupError(
        code: String,
        message: String,
        jsonOutput: Bool,
        exitCode: Int32 = 1
    ) -> Int32 {
        if jsonOutput {
            print(AgentCommandOutcome.failure(code: code, message: message).toJSONValue().encodedString(prettyPrinted: true))
        } else {
            fputs("Error (\(code)): \(message)\n", stderr)
        }
        return exitCode
    }
}
