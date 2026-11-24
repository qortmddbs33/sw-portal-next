-- SW-PORTAL 4.0verMACBOOK — 소프트 삭제 행의 7일 후 완전 제거
--
-- 배경: 앱의 "삭제"는 소프트 삭제다(entity_store.deleted=true). 화면에서는 사라지지만
-- 행은 남아 있어 이름·이메일·부서 등 개인정보가 무기한 보관된다. 되돌릴 여지를 일주일
-- 남기고, 그 뒤에는 실제로 지운다. 로컬 캐시 쪽은 앱이 시작할 때 같은 기준으로 지운다
-- (core/repo/entity-sync.ts 의 SOFT_DELETE_RETENTION_DAYS — 값을 바꾸면 양쪽 모두 수정).
--
-- ★ dirty = false 조건이 핵심이다.
--   백업 러너(scripts/backup-to-notion.ts)는 dirty=true 인 행을 보고 Notion 페이지를
--   archive 한다. 아카이브가 끝나기 전에 행을 지우면 러너가 대상을 영원히 못 보게 되어
--   Notion 에 페이지가 그대로 남는다(조용한 데이터 불일치). dirty=false 가 "백업 완료"
--   표시이므로 이걸 게이트로 쓴다.
--
-- updated_at 을 삭제 시각으로 사용한다: 소프트 삭제 후에는 그 행을 아무도 수정하지
-- 않고, 백업 러너는 synced_at 만 갱신하므로(updated_at 은 건드리지 않음) 안전하다.

-- ── 1. 무엇이 지워질지 먼저 확인 (드라이런) ────────────────────────────────
select entity,
       count(*)                as 삭제대상,
       min(updated_at)::date   as 가장_오래된_삭제,
       max(updated_at)::date   as 가장_최근_삭제
  from public.entity_store
 where deleted = true
   and dirty   = false
   and updated_at < now() - interval '7 days'
 group by entity
 order by 삭제대상 desc;

-- ── 2. 실제 제거 ───────────────────────────────────────────────────────────
delete from public.entity_store
 where deleted = true
   and dirty   = false
   and updated_at < now() - interval '7 days';

-- ── 3. 아직 백업이 안 끝나 보류된 행 (있으면 백업 러너가 안 돌고 있다는 신호) ──
select entity, count(*) as 백업대기중_보류
  from public.entity_store
 where deleted = true
   and dirty   = true
 group by entity;


-- ─────────────────────────────────────────────────────────────────────────────
-- 자동 실행 설정 (둘 중 하나 선택)
--
-- (A) pg_cron — 앱·로그인 상태와 무관하게 서버에서 돈다. 권장.
--     확장 확인:  select * from pg_available_extensions where name = 'pg_cron';
--
--   create extension if not exists pg_cron;
--   select cron.schedule(
--     'entity-store-purge',
--     '17 4 * * *',                       -- 매일 04:17 (백업 러너와 시간 겹치지 않게)
--     $$delete from public.entity_store
--        where deleted = true and dirty = false
--          and updated_at < now() - interval '7 days'$$
--   );
--
--   등록 확인:  select jobid, schedule, jobname from cron.job;
--   해제:      select cron.unschedule('entity-store-purge');
--
-- (B) pg_cron 이 없으면 — 서버 맥북의 launchd 일일 잡에서 위 delete 문을 psql 로 실행.
--     백업 러너(backup-to-notion)와 같은 스케줄러에 하루 1회로 붙이면 된다.
-- ─────────────────────────────────────────────────────────────────────────────
