-- SW-PORTAL 4.0verMACBOOK — entity_store에 Realtime(postgres_changes) 활성화
--
-- Assetify 데스크탑 앱이 entity_store 행 변경(계정 등)을 Realtime 구독으로 받아
-- 로컬 SQLite 캐시에 즉시 반영하기 위해 필요하다. 지금까지 이 앱에서 Realtime을
-- 쓴 적이 없어 누락되어 있었다.
--
-- RLS 변경은 불필요 — 구독 클라이언트도 REST와 동일하게 service_role 키로만 붙는다.
--
-- ⚠ `alter publication ... add table` 은 멱등이 아니다(이전 버전 주석이 틀렸다).
--   이미 멤버인 테이블에 대해 42710 duplicate_object 로 실패하고, IF NOT EXISTS 절도
--   없다. 그래서 pg_publication_tables 를 먼저 확인해 실제로 멱등하게 만든다.
--   publication 이 FOR ALL TABLES 로 생성된 경우 개별 추가가 불가능한데(55000),
--   그때는 이미 모든 테이블이 포함된 상태이므로 통과시킨다.

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'entity_store'
  ) then
    begin
      alter publication supabase_realtime add table public.entity_store;
      raise notice 'entity_store 를 supabase_realtime publication 에 추가했습니다.';
    exception
      when object_not_in_prerequisite_state then
        raise notice 'supabase_realtime 이 FOR ALL TABLES 입니다 — 추가 불필요.';
    end;
  else
    raise notice 'entity_store 는 이미 publication 에 있습니다 — 변경 없음.';
  end if;
end $$;

-- DELETE 이벤트에 이전 행 값을 실어 보내려면 replica identity 가 필요하다.
-- 기본값(primary key)이면 payload.old 에 (entity, id) 만 와서 updated_at 이 빠지고,
-- core/repo/live-sync.ts 의 applyRow 가 cacheMarkDeleted 에 undefined 를 넘기게 된다.
-- 앱은 소프트 삭제(UPDATE)만 하므로 필수는 아니지만, Studio/psql 에서 직접 하드 삭제할
-- 때도 캐시가 정상 반영되도록 full 로 올린다. 행 수가 적어 WAL 증가는 무시할 만하다.
alter table public.entity_store replica identity full;

-- 확인용 — 적용 후 1행이 나와야 한다.
select schemaname, tablename
  from pg_publication_tables
 where pubname = 'supabase_realtime' and tablename = 'entity_store';
