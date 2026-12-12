-- 졸업요건 계산기 댓글용 테이블
-- 수파베이스 > SQL Editor 에 통째로 붙여넣고 Run 하면 돼요.
-- 여러 번 실행해도 괜찮아요(이미 만든 프로젝트에 다시 돌리면 최신 상태로 맞춰져요). 기존 댓글은 지워지지 않아요.

create extension if not exists pgcrypto with schema extensions;

create table if not exists public.comments (
  id         bigint generated always as identity primary key,
  name       text check (name is null or char_length(name) <= 20),
  cohort     text check (cohort is null or cohort ~ '^2[0-9]$'),
  body       text not null check (char_length(btrim(body)) between 1 and 500),
  reply      text,                              -- 제작자 답글 (대시보드에서 직접 입력)
  hidden     boolean not null default false,    -- true로 바꾸면 사이트에서 숨김
  created_at timestamptz not null default now()
);
-- 삭제용 비밀번호: 4자리 숫자를 bcrypt로 해시해서 저장 (원래 숫자는 저장하지 않음)
alter table public.comments add column if not exists pin_hash  text;
alter table public.comments add column if not exists pin_fails int not null default 0;  -- 비밀번호 틀린 횟수

-- ===== 권한 =====
-- 방문자(anon)는 테이블을 직접 쓰거나 지울 수 없고, 아래 두 함수(add_comment, delete_comment)로만 가능
-- 읽기도 공개 칼럼만 (pin_hash, pin_fails는 못 읽음)
-- (수파베이스는 새 테이블에 anon 권한을 넓게 주기 때문에 RLS와 별개로 권한을 좁혀 둠)
alter table public.comments enable row level security;
revoke all on public.comments from anon, authenticated;
grant select (id, name, cohort, body, reply, hidden, created_at) on public.comments to anon;

drop policy if exists "숨기지 않은 댓글은 누구나 읽기" on public.comments;
create policy "숨기지 않은 댓글은 누구나 읽기"
  on public.comments for select to anon
  using (hidden = false);
-- 예전 버전의 직접 쓰기 정책은 이제 쓰지 않음
drop policy if exists "누구나 새 댓글 쓰기 (답글·숨김 필드는 못 건드림)" on public.comments;

-- ===== 서버 쪽 도배 방지: 전체 기준 1분에 5개까지 =====
-- (사이트의 30초 제한은 브라우저에만 있어서 curl 등으로 우회 가능)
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

-- ===== 댓글 쓰기 =====
-- 닉네임·학번·내용·비밀번호만 받음. 날짜·답글·숨김은 서버가 정함
create or replace function public.add_comment(p_name text, p_cohort text, p_body text, p_pin text)
returns bigint
language plpgsql security definer set search_path = public, extensions as $$
declare new_id bigint;
begin
  if p_pin is null or p_pin !~ '^[0-9]{4}$' then
    raise exception '비밀번호는 숫자 4자리예요.';
  end if;
  insert into public.comments (name, cohort, body, pin_hash)
  values (nullif(btrim(p_name), ''), nullif(p_cohort, ''), p_body, crypt(p_pin, gen_salt('bf')))
  returning id into new_id;
  return new_id;
end $$;

-- ===== 내 댓글 삭제 =====
-- 결과: ok(삭제됨) / wrong(비밀번호 틀림) / locked(5번 틀려서 잠김) / nopin(비밀번호 없이 쓴 예전 댓글) / notfound
-- 4자리는 경우의 수가 1만 개뿐이라, 댓글마다 5번 틀리면 잠가서 무작위 대입을 막음
create or replace function public.delete_comment(p_id bigint, p_pin text)
returns text
language plpgsql security definer set search_path = public, extensions as $$
declare c record;
begin
  select pin_hash, pin_fails into c from public.comments where id = p_id and hidden = false for update;
  if not found then return 'notfound'; end if;
  if c.pin_hash is null then return 'nopin'; end if;
  if c.pin_fails >= 5 then return 'locked'; end if;
  if p_pin is not null and p_pin ~ '^[0-9]{4}$' and crypt(p_pin, c.pin_hash) = c.pin_hash then
    delete from public.comments where id = p_id;
    return 'ok';
  end if;
  update public.comments set pin_fails = pin_fails + 1 where id = p_id;
  return case when c.pin_fails + 1 >= 5 then 'locked' else 'wrong' end;
end $$;

revoke all on function public.add_comment(text, text, text, text) from public;
revoke all on function public.delete_comment(bigint, text) from public;
revoke all on function public.comments_rate_limit() from public, anon, authenticated;
grant execute on function public.add_comment(text, text, text, text) to anon;
grant execute on function public.delete_comment(bigint, text) to anon;
