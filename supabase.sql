-- 졸업요건 계산기 댓글용 테이블
-- 수파베이스 > SQL Editor 에 통째로 붙여넣고 Run 하면 돼요.

create table public.comments (
  id         bigint generated always as identity primary key,
  name       text check (name is null or char_length(name) <= 20),
  cohort     text check (cohort is null or cohort ~ '^2[0-9]$'),
  body       text not null check (char_length(btrim(body)) between 1 and 500),
  reply      text,                              -- 제작자 답글 (대시보드에서 직접 입력)
  hidden     boolean not null default false,    -- true로 바꾸면 사이트에서 숨김
  created_at timestamptz not null default now()
);

-- 보안 규칙: 방문자는 "숨기지 않은 댓글 읽기"와 "새 댓글 쓰기"만 가능
-- 수정·삭제·답글 달기·숨김 해제는 불가 (제작자만 대시보드에서 가능)
alter table public.comments enable row level security;

create policy "숨기지 않은 댓글은 누구나 읽기"
  on public.comments for select to anon
  using (hidden = false);

create policy "누구나 새 댓글 쓰기 (답글·숨김 필드는 못 건드림)"
  on public.comments for insert to anon
  with check (reply is null and hidden = false);

grant select, insert on public.comments to anon;

-- ===== 보안 보강 (2026-12-12 추가) =====
-- 이미 위쪽을 실행한 프로젝트는 이 아래만 SQL Editor에 붙여넣고 Run 하면 돼요.

-- 1) 방문자(anon)는 name·cohort·body 세 칸만 쓸 수 있게
--    created_at(날짜 조작으로 맨 위 고정)·reply·hidden은 아예 못 넣고, 수정·삭제 권한도 회수
--    (수파베이스는 새 테이블에 anon 권한을 넓게 주기 때문에 RLS와 별개로 권한도 좁혀 둠)
revoke insert, update, delete, truncate on public.comments from anon, authenticated;
grant insert (name, cohort, body) on public.comments to anon;

-- 2) 서버 쪽 도배 방지: 전체 기준 1분에 5개까지
--    (사이트의 30초 제한은 브라우저에만 있어서 curl 등으로 우회 가능)
create or replace function public.comments_rate_limit() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if (select count(*) from public.comments where created_at > now() - interval '1 minute') >= 5 then
    raise exception '댓글이 너무 많아요. 잠시 후 다시 시도해 주세요.';
  end if;
  return new;
end $$;

drop trigger if exists comments_rate_limit on public.comments;
create trigger comments_rate_limit before insert on public.comments
for each row execute function public.comments_rate_limit();
