# 서울시립대 컴퓨터과학부 졸업요건 계산기 · 평점 시뮬레이터 (21~26학번)

성적표 엑셀(대학행정 > 수업/성적 > 성적표조회 > 전체성적조회)을 올리면
졸업요건 충족 여부, 남은 학점, 학점포기·재수강 평점 시뮬레이션을 보여주는 계산기예요.

- 성적표 파일은 브라우저 안에서만 처리되고 어디에도 전송되지 않아요.
- 하단 "제작자에게 한마디" 댓글은 수파베이스(Supabase)에 저장돼요. 성적 데이터는 함께 보내지 않아요.
- 댓글을 쓸 때 정한 비밀번호 4자리로 내 댓글을 지울 수 있어요. 비밀번호는 해시로만 저장되고, 5번 틀리면 그 댓글은 직접 지울 수 없게 잠겨요.
- 참고용이에요. 최종 졸업 여부는 학사정보 졸업사정으로 확인하세요.

## 파일
| 파일 | 내용 |
|---|---|
| `index.html` | 계산기 전체 (한 파일) |
| `supabase.sql` | 댓글 테이블, 보안 규칙(RLS·권한), 쓰기/삭제 함수, 도배 방지. 수파베이스 SQL Editor에서 실행 (여러 번 실행해도 됨) |

## 댓글 설정
1. 수파베이스 프로젝트 생성 → SQL Editor에서 `supabase.sql` 실행
2. Project Settings → API Keys의 Project URL, **Publishable key**(`sb_publishable_…`)를 `index.html`의 `SB_URL`, `SB_KEY`에 입력
   (Secret key `sb_secret_…`는 절대 넣지 말 것. 예전 anon/service_role 키는 2027년 초 폐지 예정이라 쓰지 않음)
3. 답글은 Table Editor의 `reply` 칸에, 숨기기는 `hidden`을 true로

## 배포
깃허브 Settings → Pages → main 브랜치 선택. 이후 main에 올리면 자동 갱신.

made by dongpal
