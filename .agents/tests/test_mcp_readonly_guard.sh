#!/usr/bin/env bash
# mcp-readonly-guard.sh: scout and board-scout may only call MCP read actions; others are untouched; server name is ignored.
. "$(dirname "$0")/lib.sh"; mkrepo
g() { hook mcp-readonly-guard.sh "$(jq -nc --arg t "$1" --arg a "$2" '{agent_type:$a,tool_name:$t}')"; }
U=mcp__c2c77806-f07c-4fc8-bbd3-d640093b8cda
g_scout() { g "${U}__$1" scout; }
g_decision() { decision "$(g "${U}__$1" board-scout)"; }
for a in get_issue list_comments read_file_content search_docs query_x fetch_y find_z extract_images describe_c resolve-library-id; do
  check "allow $a" "" "$(g ${U}__$a scout)"
done
for a in save_issue delete_comment create_issue update_file share_file batch_write; do
  out=$(g ${U}__$a board-scout); check "deny $a" deny "$(decision "$out")"
done
# CamelCase, kebab-case and "retrieve": words are split at _, - and case changes
for a in RetrieveEntities SearchEntities ListIssues GetCurrentUser DescribeEntityTypes QueryIssueActivity listIssues \
  retrieve_entities retrieve-entities GetURLPreview getS3Object ResolveLibraryId list_pull_requests get_comment \
  list_merge_requests get_merge_request get_workflow_run get_project_update get_issue_updates list_archived_issues list_open_issues \
  get_commit GetPost read_export get_post_comments; do
  bg "allow $a" "" g_scout "$a"
done
for a in CreateIssue UpdateIssue DeleteComment PostComment BulkUpdateIssue MergeIssueLabels RestoreIssue SetReminder \
  ShareDocument PinDocument ResolveComment resolve_comment RunAutomation SaveReviewCriterion UpsertProjectUpdateDraft \
  RetryPullRequestCheck PrepareFileUpload EnablePullRequestAutoMerge GetAndDelete get_or_create_issue SearchAndReplace \
  ListAndArchive getdelete Getdelete get_and_delete2 GetURLAndDelete list-then-remove fetchAndMarkRead get_or_open_session \
  find_and_merge get_commit_and_push get_post_delete retrieveOrInsert notion-update-page; do
  bg "deny $a" deny g_decision "$a"
done
# resolve is a lookup only as "resolve <noun> [noun] id"; a joined name needs a read verb after every joiner;
# run, order, schedule and other nouns are readable only directly after the read verb
for a in resolve_package_ids search_and_fetch GetThenList get_run_logs GetRun get_order get_schedule get_charge get_book list_orders get_email get_purchase get_deposit get_checkout; do
  bg "allow $a" "" g_scout "$a"
done
for a in resolve_review_thread_by_id resolve_comment_id resolve_issue_ids resolve_user_by_id resolve_conversation_id ResolveReviewId \
  resolve_thread resolve_id FindAndBook fetchAndStore read_and_forward get_and_resolve get_or_insert_row get_terms_and_conditions get_and \
  find_flight_book get_user_notify list_then_reply search_schedule_meeting get_invoice_pay fetch_item_buy get_card_charge \
  get_payment_refund get_funds_transfer get_message_forward get_page_store get_cart_order get_job_run get_email_reply; do
  bg "deny $a" deny g_decision "$a"
done
settle
contains "reason" "read-only" "$(g ${U}__save_issue scout)"
contains "user line" "systemMessage" "$(g ${U}__save_issue scout)"
check "server named get is not enough" deny "$(decision "$(g mcp__get__save_issue scout)")"
check "lead untouched" "" "$(g ${U}__save_issue "")"
check "coder untouched" "" "$(g ${U}__save_issue coder)"
check "no agent_type" "" "$(hook mcp-readonly-guard.sh '{"tool_name":"mcp__x__save"}')"
contains "event log" "deny	${U}__save_issue" "$(cat .agents/work/harness-events.log)"
check "malformed" "" "$(hook mcp-readonly-guard.sh 'nope')"
done_
