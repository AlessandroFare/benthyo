-- 083_site_submission_withdraw.sql
-- A diver who misfiled a suggestion can take it back while it is still open.
-- Once a moderator has resolved it the row is a moderation record (and, when
-- approved, the live site's provenance), so it is no longer the diver's to
-- delete.
create policy site_submissions_delete on site_submissions
  for delete using (
    submitter_id = auth.uid() and status = 'open'
  );
