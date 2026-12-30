# 놀러가자 1.6.2 (빌드 14)

**[Android APK 다운로드](https://github.com/deersoul/NRGJ/releases/download/v1.6.2/NRGJ-1.6.2.apk)** · [웹에서 바로 실행](https://deersoul6662.xyz/NRGJ) · [릴리스 정보와 파일 검증](https://github.com/deersoul/NRGJ/releases/tag/v1.6.2)

[개인정보처리방침](https://deersoul6662.xyz/NRGJ/privacy/) · [텍스트 원문](https://deersoul6662.xyz/NRGJ/privacy/policy.txt)

**Android 7.0 이상**에서 설치할 수 있습니다. Android 6.0에서는 [1.6.0 APK](https://github.com/deersoul/NRGJ/releases/download/v1.6.0/NRGJ-1.6.0.apk) 또는 [웹 앱](https://deersoul6662.xyz/NRGJ)을 이용하세요.

Flutter로 만든 국내 당일치기 여행 뽑기 앱입니다. 여행 조건과 코스는 현재 기기 또는 브라우저에 저장합니다.

## 1.6.2 변경 사항

- Android 앱을 새로 실행하면 캠핑카 인트로가 2초간 나타납니다. 이때 여행지 목록과 저장한 기록을 불러옵니다. 기기에서 자료를 읽는 데 시간이 더 걸리면 준비가 끝난 뒤 홈이 열립니다.
- 메인 화면에서 뒤로 가기를 한 번 누르면 하단에 종료 안내가 표시됩니다. 2초 안에 한 번 더 누르면 앱이 종료됩니다. 여행 조건이나 장소 상세 화면에서는 한 번만 눌러 이전 화면으로 돌아갑니다.
- 웹에서는 기존처럼 인트로 없이 홈이나 공유받은 여행 코스를 바로 열 수 있습니다.

| 캠핑카 인트로 | 뒤로 가기 종료 안내 |
|:---:|:---:|
| <img src="docs/screenshots/intro.png" width="240" alt="캠핑카와 놀러가자 로고가 있는 시작 화면"> | <img src="docs/screenshots/exit.png" width="240" alt="메인 화면 하단에 표시된 종료 안내"> |

### Android 업데이트 안내

1.5.0부터 배포한 GitHub APK와 같은 키로 서명했습니다. 지원 기기에서는 기존 앱을 삭제하지 않고 업데이트할 수 있습니다. 이전 디버그 서명 APK는 덮어쓸 수 없으며, 앱을 삭제하면 저장한 코스와 여행 기록도 삭제됩니다.

![코스 사진과 장소 상세 화면](preview/visit.png)

## 이용 방법

1. 홈에서 자차·대중교통·도보 중 하나를 고릅니다. **조건 변경**에서 출발지, 이동 수단, 편도 시간, 출발과 귀가 시간, 인원, 예산을 정합니다. 출발지를 누르면 시·도별로 탐색하거나 전국에서 지역과 장소를 검색할 수 있습니다. 예를 들어 해남이나 진천을 입력하면 해당 군의 대표 지점과 실제 장소가 나옵니다. 읍·면·동이나 도로명은 등록 장소의 주소에서 찾습니다. **현재 위치**를 누르면 확인한 시점의 GPS 좌표를 출발지로 사용합니다. 이동한 뒤 새 위치에서 출발하려면 다시 눌러 주세요.
2. **희망 목적지**를 비워 두면 무작위로 고릅니다. 시·군이나 광역시 전체 또는 지역 대표 지점과 등록 장소 기준 직선 반경 3·5·10·20·30km 안으로 제한할 수 있습니다. 선택 후에는 **목적지 적용**과 **조건 적용하기**를 차례로 누릅니다.
3. **한 번에 뽑기**는 최대 네 곳을 미리 정합니다. **도착할 때마다**는 한 곳씩 뽑습니다. 첫 장소부터 자동 저장합니다. 앱을 다시 열고 홈의 **첫 장소 이어가기**를 누르면 마지막으로 뽑은 장소가 나옵니다. 다시 뽑으면 최신 장소로 바뀌고, 도착 전에 종료하면 방문 기록이 남지 않습니다. 첫 목적지에 도착하면 화면 아래 **도착 완료 · 다음 장소 뽑기**를 한 번 누르세요. GPS 확인 없이 예정 시각과 예상 비용으로 방문을 기록하고 남은 시간과 예산에 맞춰 다음 한 곳을 추천합니다. 실제 도착 시각과 지출을 반영하거나 GPS를 확인하려면 먼저 **시간·비용 수정**을 누르세요. 다음 장소가 없으면 **여행 마치기**가 표시됩니다.
4. 저장된 출발지가 없을 때 위치 권한을 요청합니다. 허용하면 기기에서 좌표가 속한 도시를 찾아 도시 이름만 저장합니다. 권한 거부, 시간 초과, 국내 경계 밖이면 서울을 사용합니다. 재실행 시에는 마지막으로 적용한 출발지를 복원합니다. 이후 GPS는 사용자가 누를 때만 요청합니다. 대표 좌표 반경 1km 안에 있으면 도착 확인을 돕습니다. 직접 확인도 가능합니다. GPS로 확인하면 현재 시각이 일정의 직전 시각보다 이르지 않을 때 자동으로 입력됩니다. 직접 확인은 예정 시각을 기본값으로 사용합니다.
5. 스피커 버튼으로 배경음악을 켜고 끕니다. 첫 실행은 꺼짐입니다. 웹에서는 재방문 시 첫 화면 터치 후 재생합니다.
6. 코스는 북마크로 보관하고, 여행은 종료 시 확인한 장소만 기록합니다. 기록 삭제 시 해당 여행에서만 방문한 장소는 다시 추천될 수 있습니다.

## 카카오톡으로 코스 공유하기

1. 뽑은 코스나 보관함, 진행 중인 여행, 여행 기록에서 **코스 화면**을 엽니다.
2. 오른쪽 위 **코스 공유하기**를 누르고 장소와 비용을 확인합니다. **공유하기**에서 카카오톡을 선택하거나 **링크 복사**를 눌러 채팅방에 붙여 넣습니다.
3. 상대방이 링크를 누르면 앱 설치나 위치 권한 없이 웹에서 같은 순서의 장소, 도착·귀가 시각, 이동 수단, 인원과 구간별 비용을 확인할 수 있습니다. **보관함에 저장**을 누르면 해당 브라우저에 저장됩니다.

링크를 가진 누구나 출발 도시와 위 정보를 볼 수 있습니다. 정확한 출발 좌표, 출발지 상세 이름, 예산, 방문 확인 내역은 담지 않습니다. 링크에는 공유 시점까지 뽑힌 일정이 들어갑니다. 이후 변경한 코스를 보내려면 새 링크를 공유하세요. 링크가 잘렸거나 해당 장소가 목록에서 삭제되면 새 코스를 임의로 뽑지 않고 안내 문구를 표시합니다.

기본 주소와 기존 `/NRGJ/share`는 앱을 소개합니다. `/NRGJ/course/…` 링크는 코스 전용 이미지와 방문지 수, 시각, 이동 수단, 인원이 담긴 미리보기를 제공합니다. 공유 카드는 `flutter test tool/share_card.dart`로 다시 생성합니다.

시·군·구 경계는 국가공간정보포털(V-World), 공공데이터포털의 2023년 7월 자료를 가공한 [KnellBalm/kr-admin-geojson](https://github.com/KnellBalm/kr-admin-geojson)의 `sig.geojson`을 사용합니다. `python tool/city_boundaries.py`로 기기 내 판별용 `assets/cities.json`을 생성합니다. 단순화된 경계와 위치 오차로 경계 인근에서 다른 도시가 표시될 수 있습니다.

## 비용 계산

- 여행 결과의 비용 내역을 누르면 귀가 구간을 포함한 왕복 이동비와 일행 전체의 장소 비용을 확인할 수 있습니다. 도착 확인에서 두 항목을 따로 수정할 수 있습니다. 이전 버전에서 도착 처리한 장소는 기록된 지출 합계를 유지하고 당시의 교통비를 추정해 나눕니다.
- 직선거리의 1.38배를 예상 이동거리로 사용합니다. 자차는 한 대 기준으로 km당 230원을 적용해 각 구간에서 100원 단위로 올림합니다. 대중교통은 구간마다 1인당 10km까지 1,600원, 이후 1km당 120원을 올림 거리 기준으로 더합니다. 850m 미만은 도보로 계산하며 실제 노선과 환승 할인은 반영하지 않습니다.

## 추천 기준과 한계

- 한국관광공사 TourAPI에서 받은 33,228곳을 추천합니다. 관광지 12,809곳, 음식점 12,790곳, 카페·찻집 등 3,477곳, 문화시설 2,838곳, 쇼핑 1,314곳입니다. 맛집은 음식점 분류를 뜻하며 평점 순위는 반영하지 않습니다.
- 시·군·구 단위 출발지 257곳을 시·도별로 모았습니다. 대표 지점은 해당 지역 장소 분포의 중앙에 가까운 곳으로, 군은 이름이 같은 읍을 우선합니다. 더 정확한 출발지를 원하면 장소를 선택하거나 현재 위치를 사용하세요. 실제 입구, 영업시간이나 가격은 달라질 수 있습니다. 지도 보기는 카카오맵 외부 검색을 엽니다.
- 도심 또는 장소 간 직선거리에 보정 계수를 곱합니다. 이동 수단별 평균 시간과 일행 전체의 이동비 및 활동별 가정 금액을 합산합니다. 숙박비, 주차비, 통행료는 제외합니다. 실시간 교통·영업 정보나 예약 요금은 조회하지 않습니다. 제주와 울릉은 각각 같은 지역 안에서만 추천합니다. 다른 섬의 배편이나 도로 연결 여부는 따로 확인해야 합니다.
- 출발 좌표, 조건과 여행 기록은 기기 내 SharedPreferences에 저장합니다. 앱 삭제 또는 사이트 데이터 삭제 시 사라질 수 있습니다. 계정 동기화, 백그라운드 위치 추적은 없습니다.

## 사진과 장소 상세

- 장소 이름 또는 **상세 정보**를 누르면 설명, 영업시간 또는 이용시간, 휴무일, 주차 정보, 문의처가 표시됩니다. 원본에 없는 항목은 정보 없음으로 표시합니다. 지도와 주소 복사도 사용할 수 있습니다.
- 등록된 문의 번호가 있으면 코스 카드와 상세 화면에서 **전화 걸기**를 누르세요. 여러 번호가 있으면 하나를 선택할 수 있습니다. 전화 앱에서 번호를 확인한 뒤 직접 통화를 시작합니다. 전화 앱이 열리지 않으면 번호를 복사할 수 있습니다.
- 대표 사진과 추가 사진은 손으로 넘기거나 좌우 버튼을 눌러 확인합니다. 사진을 누르면 전체 화면으로 볼 수 있습니다.
- [한국관광공사 국문 관광정보 서비스](https://www.data.go.kr/data/15101578/openapi.do)의 detailImage2에서 추가 사진을, detailCommon2와 detailIntro2에서 방문 정보를 받습니다. 사진 목록과 전화번호가 담긴 방문 정보는 코스 카드가 표시될 때, 설명은 상세 화면을 열 때 요청합니다. 최근 응답 120건을 기기에 최대 24시간 보관합니다. API 이용량이나 연결 상태에 따라 일부 정보가 표시되지 않을 수 있습니다.
- 사용자는 별도 가입이나 인증키 입력 없이 이용합니다. 앱은 장소 ID와 조회할 항목만 서버에 보냅니다. 운영자 인증키는 서버에서 관리합니다. 사용자가 여행 중 선택한 좌표, 경로와 예산은 상세 정보 조회에 보내지 않습니다.


- 사진이 있는 24,989곳은 코스, 여행 중, 보관한 코스와 기록 상세에서 대표 사진을 표시합니다. 사진을 누르면 확대할 수 있습니다. 전체 일정이나 추천 순서는 사진 유무에 영향을 받지 않습니다.
- 사진은 한국관광공사 서버에서 HTTPS로 불러옵니다. 대표 사진 로딩이 실패하면 썸네일을 시도하고, 연결되지 않으면 다시 불러올 수 있습니다. 사진이 없는 곳도 장소명과 주소가 표시됩니다.
- TourAPI의 firstimage, firstimage2와 cpyrhtDivCd를 함께 저장합니다. [공공누리 제1유형](https://www.kogl.or.kr/info/licenseType1.do) 및 [제3유형](https://www.kogl.or.kr/info/licenseType3.do) 사진만 사용합니다. 원본 비율을 유지하고 제공처와 유형을 표시합니다.
- 사진 정보가 없는 이전 코스도 현재 목록에 같은 TourAPI 콘텐츠 ID가 있으면 사진을 표시합니다. 인터넷에서 사진을 불러올 때 인증키와 사용자 좌표를 전송하지 않습니다.

## 한국관광공사 TourAPI 자료 갱신

1. [국문 관광정보 서비스_GW](https://www.data.go.kr/data/15101578/openapi.do)에 활용 신청합니다. 프로젝트 루트의 .env.local에 TOUR_API_KEY= 뒤로 인증키를 입력합니다. 운영체제 환경변수 TOUR_API_KEY도 지원합니다. 키를 앱, 소스 관리, 로그에 넣지 마세요.
2. 프로젝트 루트에서 Python 3으로 `python tool/sync_tour.py --check`를 실행해 음식점 목록에 대한 접근을 확인합니다.
3. `python tool/sync_tour.py`로 KorService2의 법정동 시·군·구 목록, 분류체계와 관광지·문화시설·쇼핑·음식점 목록을 페이지 단위로 내려받습니다. 응답에서 주소와 좌표가 있는 장소만 추출합니다. 음식점 중 카페는 분류와 상호명을 활용하여 판별합니다. 주점과 일반 사후면세점, 이름과 주소가 일치하는 중복 항목 등은 제외합니다.
4. 성공하면 assets/tour.json을 교체합니다. 두 가지 코스 추천 방식 모두 새 목록을 사용합니다. 목록이 빈 배열일 때만 이전의 기본 목록으로 돌아갑니다. 기존 저장 코스는 계속 확인할 수 있습니다.
5. 변경된 목록을 적용하려면 앱을 다시 빌드합니다. 장소 목록이 바뀌면 서버용 ID 목록도 함께 갱신하고 함수를 다시 배포합니다. 기본 장소 목록은 빌드 시점 기준이며 추가 사진과 이용 정보는 별도로 조회합니다.

주소는 코스 카드나 도착 확인 화면에서 눌러 복사합니다. 기본 목록의 공원, 거리 등은 대표 주소나 동 단위로 표시합니다. TourAPI 매장의 주소는 addr1과 addr2를 결합합니다.

## 로컬 웹 실행

프로젝트 루트에서 Flutter와 Python 3을 사용합니다. 추가 사진과 방문 정보 조회에 사용할 인증키는 위의 .env.local에 저장합니다. 인증키와 생성된 빌드 파일은 Git에서 제외합니다.

```powershell
flutter pub get
flutter build web --release --no-web-resources-cdn --pwa-strategy=none
python -X utf8 tool/serve.py
```

[로컬 웹 열기](http://127.0.0.1:8732/) · 장소 목록을 갱신하면 다시 빌드하고 서버를 재시작합니다.

## Cloudflare 웹 배포

[놀러가자 웹 앱](https://deersoul6662.xyz/NRGJ)은 전용 Worker인 `deersoul-nrgj`에서 실행됩니다. `wrangler.jsonc`는 `/NRGJ`와 `/NRGJ/*` 두 경로만 연결합니다. 로컬 웹과 공개 웹은 별도 폴더에 빌드합니다.

```powershell
flutter pub get
flutter build web --release --no-web-resources-cdn --pwa-strategy=none --base-href=/NRGJ/ --output=build/cloudflare/NRGJ --dart-define=TOUR_SERVER=https://deersoul6662.xyz/NRGJ
npx wrangler deploy --dry-run --config wrangler.jsonc
npx wrangler deploy --config wrangler.jsonc
```

`build/cloudflare`에는 공개할 앱 파일만 둡니다. 장소 사진 목록과 상세 정보는 `/NRGJ/api/places/` 아래에서 기존 Supabase 함수로 전달하며, 성공한 응답은 최대 1시간 동안 캐시합니다. Cloudflare에 TourAPI 인증키를 등록할 필요가 없습니다.

## Android 마켓 제출용 빌드

패키지 이름은 `com.deershop.nrgj`입니다. 서명 설정 후 `flutter build appbundle --release`로 마켓 제출용 AAB를 만듭니다. GitHub Releases에는 직접 설치용 APK만 첨부합니다. 마켓에 제출할 때는 앱의 이용 안내에 연결한 [개인정보처리방침](https://deersoul6662.xyz/NRGJ/privacy/)과 실제 데이터 처리 설정을 함께 확인하세요. 방침을 수정할 때는 `web/privacy/index.html`과 `web/privacy/policy.txt`의 내용을 일치시킵니다.

## Android용 장소 정보 서버

- Android 앱은 기본적으로 `nrgj-tour` 전용 HTTPS 함수에 연결합니다. `flutter build apk --release`로 빌드하면 별도 설정 없이 동작합니다. 다른 서버를 쓰려면 빌드에 공개 서버 주소만 전달합니다. TourAPI 인증키를 Flutter 빌드 옵션, 번들, Git에 넣지 마세요.
- Supabase Edge Function 코드는 `supabase/functions/nrgj-tour`에 있습니다. 운영자가 선택한 프로젝트의 비밀 환경변수 `NRGJ_TOUR_API_KEY`에 공공데이터포털의 디코딩 키를 저장합니다. 프로젝트를 공유하면 해당 프로젝트의 다른 서버 함수에서도 비밀 환경변수에 접근할 수 있습니다.
- 서버는 카탈로그에 등록된 장소의 추가 이미지, 설명, 이용 정보만 조회합니다. 로그인 없는 공개 조회용이며 요청 헤더는 사용자 인증 수단이 아닙니다. 같은 실행 인스턴스의 중복 조회를 합치고 최대 500건을 24시간 재사용합니다. 요청 제한도 인스턴스 단위로 동작하며, 총 호출 한도는 운영자의 TourAPI 계정에 적용됩니다.
- 공유 프로젝트에서 배포할 때는 아래처럼 함수 이름을 지정합니다. 기존 함수나 데이터베이스를 변경할 필요가 없습니다. [Supabase의 비밀키 변경 동작](https://supabase.com/kb/troubleshooting/edge-function-versions-increment-across-all-functions-after-updating-secrets-cabff3)에 따라 비밀 환경변수를 갱신하면 프로젝트의 다른 함수도 버전이 증가하고 다음 호출 시 초기화됩니다. 일반 코드 배포 시에는 키를 다시 설정할 필요가 없습니다.
- 웹 미리보기는 같은 출처의 로컬 서버를 사용합니다. `tool/serve.py`는 로컬 테스트 전용입니다.

```powershell
supabase functions deploy nrgj-tour --project-ref <PROJECT_REF> --use-api --no-verify-jwt
flutter build apk --release --dart-define=TOUR_SERVER=https://<PROJECT_REF>.supabase.co/functions/v1/nrgj-tour
```

## 개발

- flutter pub get
- python -X utf8 tool/test_sync_tour.py
- node --test tool/test_proxy.mjs tool/test_share.mjs
- flutter analyze
- flutter test
- flutter run -d chrome
- flutter build web --release --no-web-resources-cdn --pwa-strategy=none

현재 PC의 JDK 17 경로를 android/gradle.properties에 지정했습니다. 다른 환경에서는 org.gradle.java.home을 해당 JDK 경로로 변경하거나 호환되는 JDK를 사용 중이면 해당 줄을 제거하세요. Android 패키지는 com.deershop.nrgj입니다. 배포용 APK를 만들 때는 `android/key.properties`에 `storeFile`(android 디렉터리 기준 경로), `storePassword`, `keyAlias`, `keyPassword`를 설정하세요. 서명 파일과 비밀번호는 저장소에 넣지 말고 다음 업데이트를 위해 별도로 백업하세요. 서명 설정이 없으면 릴리스에 디버그 키를 사용하지 않습니다. iOS는 macOS에서 별도 빌드와 검증이 필요합니다.

## 디자인과 오디오

- 홈 일러스트와 오리지널 연주곡 Coast Drive는 이 앱을 위해 생성했습니다. 32초 분량의 곡은 끝부분에 22ms 페이드 처리를 한 뒤 앱용 MP3로 변환했습니다.
- 원본 글꼴 [Pretendard](https://github.com/orioncactus/pretendard/blob/main/LICENSE)와 [Jua](https://github.com/google/fonts/blob/main/ofl/jua/OFL.txt)는 SIL OFL 1.1입니다. 저작권 고지와 전문은 assets/fonts와 앱의 이용 안내에서 확인 가능합니다.
- `flutter test tool/play_brand.dart`로 Android 런처 아이콘과 Google Play용 아이콘 및 그래픽 이미지를 생성합니다. 웹과 iOS 아이콘은 `flutter test tool/icons.dart`로 생성합니다.
- 로컬 웹 서버를 실행하고 `flutter test test/play_screenshots.dart --dart-define=TOUR_SERVER=http://127.0.0.1:8732`를 실행하면 휴대전화·폴더블·7인치 태블릿용 화면을 캡처합니다. Google Play용 이미지와 스크린샷은 `dist/<버전>/google-play/`에 저장됩니다.
- `flutter test test/preview_test.dart`는 `preview/`에 실제 위젯 화면을 출력합니다.
- 로컬 웹 서버가 실행 중일 때 `flutter test test/preview_test.dart --dart-define=TOUR_PHOTO_PREVIEW=true --dart-define=TOUR_SERVER=http://127.0.0.1:8732`로 실제 장소 사진 넘기기와 상세 정보를 확인하고 preview/visit.png를 생성합니다.
