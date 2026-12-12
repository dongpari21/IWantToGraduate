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
