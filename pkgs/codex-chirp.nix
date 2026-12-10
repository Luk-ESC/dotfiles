{
  lib,
  writeShellApplication,
  coreutils,
  jq,
  libnotify,
  niri,
  procps,
  zellij,
}:
let
  jqE = lib.getExe jq;
  niriE = lib.getExe niri;
  ps = lib.getExe' procps "ps";
  zellijE = lib.getExe zellij;
  notify-send = lib.getExe' libnotify "notify-send";
in
writeShellApplication {
  name = "codex-chirp";
  runtimeInputs = [ coreutils ];

  text = ''
    # Focus information is best effort and must fit the three-second hook budget.
    query() {
      timeout --kill-after=0.1s 0.3s "$@" 2>/dev/null
    }

    deliver() {
      local title=$1 message=$2 window_id=$3 pane_id=$4 action

      action=$(timeout --kill-after=1s 30s ${notify-send} \
        --app-name="Codex" \
        --action="default=Open Codex" \
        --wait \
        "$title" \
        "''${message:0:300}" || true)

      if [[ "$action" == "default" && -n "$window_id" ]]; then
        query ${niriE} msg action focus-window --id "$window_id" >/dev/null || true
      fi

      if [[ "$action" == "default" && -n "$pane_id" ]]; then
        query ${zellijE} action focus-pane-id "$pane_id" >/dev/null || true
      fi
    }

    if [[ "''${1:-}" == "--deliver" ]]; then
      deliver "''${2:-Codex}" "''${3:-Codex needs attention}" "''${4:-}" "''${5:-}"
      exit
    fi

    if (( $# > 0 )); then
      payload=$1
    else
      payload=$(</dev/stdin)
    fi
    [[ -n "$payload" ]] || payload='{}'

    cwd=$(${jqE} -r '.cwd // ""' <<< "$payload")
    project="''${cwd##*/}"
    project="''${project:-Codex}"
    thread=$(${jqE} -r '(."thread-id" // .session_id // "")[0:6]' <<< "$payload")
    hook_event=$(${jqE} -r '.hook_event_name // ""' <<< "$payload")
    event=$(${jqE} -r '.hook_event_name // .type // ""' <<< "$payload")

    if [[ "$event" == "PermissionRequest" ]]; then
      message=$(${jqE} -r \
        '.tool_input.description // .tool_input.command // ("Approval requested for " + (.tool_name // "a tool"))' \
        <<< "$payload")
      title="Codex needs approval — $project"
    else
      message=$(${jqE} -r \
        '.last_assistant_message // ."last-assistant-message" // "Task completed"' \
        <<< "$payload")
      title="Codex finished — $project"
    fi

    [[ -z "$thread" ]] || title="$title [$thread]"

    # Find the niri window belonging to the terminal that launched Codex. Niri
    # exposes the PID of each window, so walking our ancestors identifies the
    # exact terminal when several Codex sessions use the same project.
    windows=$(query ${niriE} msg --json windows) || windows='[]'

    window_for_ancestor() {
      local pid=$1
      local -a argv

      while [[ "$pid" =~ ^[0-9]+$ ]] && (( pid > 1 )); do
        # The shared app-server inherits its original terminal's environment.
        # Neither that environment nor its ancestry identifies this task.
        argv=()
        mapfile -d "" -t argv < "/proc/$pid/cmdline" 2>/dev/null || true
        if [[ "''${argv[1]:-}" == app-server ]]; then
          daemon_ancestor=true
          return
        fi

        window_id=$(${jqE} -r --argjson pid "$pid" \
          '[.[] | select(.pid == $pid)][0].id // ""' <<< "$windows")

        if [[ -n "$window_id" ]]; then
          return
        fi

        pid=$(while read -r key value _; do
          [[ "$key" == "PPid:" ]] && printf '%s\n' "$value"
        done < "/proc/$pid/status" 2>/dev/null || true)
      done
    }

    window_id=""
    daemon_ancestor=false
    window_for_ancestor "$PPID"
    pane_id=""
    session=""
    if [[ "$daemon_ancestor" == false ]]; then
      pane_id="''${ZELLIJ_PANE_ID:-}"
      session="''${ZELLIJ_SESSION_NAME:-}"
    fi

    # A terminated session can leave inherited variables behind even without
    # the shared daemon. Avoid actions against sessions that no longer exist.
    if [[ -n "$session" ]]; then
      sessions=$(query ${zellijE} list-sessions --short --no-formatting) || sessions=""
      session_live=false
      while IFS= read -r candidate; do
        [[ "$candidate" != "$session" ]] || session_live=true
      done <<< "$sessions"
      if [[ "$session_live" == false ]]; then
        session=""
        pane_id=""
      fi
    else
      pane_id=""
    fi

    # Zellij panes are children of a detached server rather than the terminal.
    # Find the client attached to this session, then follow its ancestry to the
    # Alacritty window exposed by niri.
    if [[ -z "$window_id" && -n "$session" ]]; then
      while read -r client_pid command; do
        case "$command" in
          *zellij*" -s $session" | *zellij*" -s $session "* | \
            *zellij*" attach $session" | *zellij*" attach $session "*)
            window_for_ancestor "$client_pid"
            [[ -n "$window_id" ]] && break
            ;;
        esac
      done < <(query ${ps} -eo pid=,args= || true)
    fi

    window_focused=false
    if [[ -n "$window_id" ]]; then
      window_focused=$(${jqE} -r --argjson id "$window_id" \
        '[.[] | select(.id == $id)][0].is_focused // false' <<< "$windows")
    fi

    pane_focused=true
    if [[ -n "$pane_id" ]]; then
      panes=$(query ${zellijE} action list-panes --json --all) || panes='[]'
      tabs=$(query ${zellijE} action list-tabs --json) || tabs='[]'
      pane_tab=$(${jqE} -r --argjson id "$pane_id" \
        '[.[] | select(.is_plugin == false and .id == $id and .is_focused and (.is_suppressed | not))][0].tab_id // ""' \
        <<< "$panes")
      pane_is_floating=$(${jqE} -r --argjson id "$pane_id" \
        '[.[] | select(.is_plugin == false and .id == $id)][0].is_floating // false' \
        <<< "$panes")
      active_tab=$(${jqE} -r '[.[] | select(.active)][0].tab_id // ""' <<< "$tabs")
      floating_panes_visible=$(${jqE} -r \
        '[.[] | select(.active)][0].are_floating_panes_visible // false' <<< "$tabs")

      # Zellij tracks focus separately for tiled and floating panes. A tiled
      # pane can therefore report is_focused=true while the floating layer is
      # active (and vice versa), even though it cannot receive input.
      [[ -n "$pane_tab" && "$pane_tab" == "$active_tab" && \
        "$pane_is_floating" == "$floating_panes_visible" ]] || pane_focused=false
    fi

    if [[ "$window_focused" == true && "$pane_focused" == true ]]; then
      exit
    fi

    if [[ -n "$hook_event" ]]; then
      nohup "$0" --deliver "$title" "$message" "$window_id" "$pane_id" \
        </dev/null >/dev/null 2>&1 &
    else
      deliver "$title" "$message" "$window_id" "$pane_id"
    fi
  '';

  meta = {
    description = "Clickable Codex attention notifications for niri";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
    mainProgram = "codex-chirp";
  };
}
