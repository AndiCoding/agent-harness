#!/usr/bin/env bash
# usage: PreToolUse hook (matcher mcp__.*). Reads the tool call JSON on stdin.
# output: for scout and board-scout only, deny MCP tools whose action name (after the last "__") is not a read:
#         split into words at _ - and case changes, the first must be a read verb and none a write verb;
#         "resolve" only as "resolve <noun> [noun] id"; after "and", "then", "or" only another read verb.
#         Server names (often UUIDs) are never matched. Silent otherwise.
# verify: .agents/tests/test_mcp_readonly_guard.sh
. "$(dirname "$0")/lib.sh"
case "$(inp '.agent_type // empty')" in scout|board-scout) ;; *) exit 0 ;; esac
tool=$(inp '.tool_name // empty'); act=${tool##*__}
# GetURLPreview, get_url_preview and get-url-preview all become " get url preview "; digits only separate.
words=$(printf '%s' "$act" | LC_ALL=C sed -E 's/([A-Z]+)([A-Z][a-z])/\1 \2/g; s/([a-z0-9])([A-Z])/\1 \2/g' | LC_ALL=C tr 'A-Z' 'a-z' | LC_ALL=C tr -c 'a-z' ' ')
words=" $(echo $words) "
read_only() {
  case "$words" in
    " get "*|" list "*|" read "*|" search "*|" query "*|" fetch "*|" find "*|" extract "*|" describe "*|" retrieve "*) ;;
    # "resolve" is also a write (ResolveComment): it only reads as the lookup "resolve <one or two nouns> id(s)".
    " resolve "*)
      printf '%s' "$words" | grep -Eq '^ resolve( [a-z]+){1,2} ids? $' || return 1
      case "$words" in *" by "*|*" thread"*|*" comment"*|*" issue"*|*" conversation"*|*" review"*) return 1 ;; esac ;;
    *) return 1 ;;
  esac
  # A name that joins actions (FindAndBook) reads only if a read verb follows every joiner.
  prev=
  for w in $words; do
    case "$prev" in and|then|or)
      case "$w" in get|list|read|search|query|fetch|find|extract|describe|retrieve) ;; *) return 1 ;; esac ;;
    esac
    prev=$w
  done
  case "$prev" in and|then|or) return 1 ;; esac
  # Write words that are nouns only right after the read verb (get_commit) or in these pairs (list_merge_requests, get_workflow_run).
  rest=$(printf '%s' "$words" | sed -E 's/^ (get|list|read|fetch|find|retrieve) (commit|post|export|run|order|schedule|store|book|charge|refund|transfer|reply|email|purchase|deposit|checkout) / \1 /;s/ merge (requests? )/ \1/g; s/ (workflow|check) run / \1 /g; s/ (status|project|initiative) update / \1 /g')
  for w in $rest; do
    case "$w" in
      create|update|delete|remove|add|set|edit|write|save|send|post|publish|unpublish|merge|move|archive|unarchive|restore|retire) return 1 ;;
      assign|unassign|close|reopen|submit|upload|share|unshare|pin|unpin|run|rerun|execute|exec|start|stop|restart|cancel|retry) return 1 ;;
      replace|upsert|patch|put|insert|drop|rename|enable|disable|approve|reject|invite|trigger|prepare|destroy|purge|clear|reset) return 1 ;;
      revoke|grant|mark|complete|lock|unlock|subscribe|unsubscribe|follow|unfollow|copy|duplicate|clone|import|export|deploy|apply) return 1 ;;
      commit|push|make|generate|init|sync|dismiss|acknowledge|snooze|unlink|attach|detach|transfer|activate|deactivate) return 1 ;;
      terminate|kill|invoke|call|toggle|change|modify|append|prepend|register|deregister) return 1 ;;
      book|reserve|store|forward|reply|notify|email|schedule|reschedule|order|pay|buy|purchase|sell|charge|refund|transfer) return 1 ;;
      redeem|checkout|withdraw|deposit|accept|decline|confirm|sign|mute|unmute|hide|unhide|ban|unban|escalate|overwrite|truncate) return 1 ;;
      erase|wipe|rollback|revert|undo|redo|migrate|install|uninstall|upgrade|downgrade|provision) return 1 ;;
    esac
  done
  return 0
}
read_only && exit 0
harness_event mcp-readonly-guard deny "$tool" - -
pre_decide deny "[harness] scout and board-scout use MCP read-only (get, list, read, search, query, retrieve, fetch, find, extract, describe, resolve...id, and no write word). '$act' is not a read action. Return a proposal in your report; the lead asks the user and writes." "[harness] Blocked MCP write '$act' by a read-only agent."
exit 0
