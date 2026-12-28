# 새 버전을 App Store Connect 에 준비하고 심사에 제출한다.
#
# 사용 (저장소 루트에서, fastlane/.env.default 의 ASC 키를 불러온 뒤):
#   set -a; . fastlane/.env.default; set +a
#   bundle exec ruby Scripts/asc_release.rb prepare <새버전> <이전버전>
#   bundle exec ruby Scripts/asc_release.rb attach  <새버전>   # 빌드 처리 완료 후
#   bundle exec ruby Scripts/asc_release.rb submit  <새버전>
#
# prepare: 버전 생성, 릴리스 노트(fastlane/metadata/<loc>/release_notes.txt),
#          en-US·ja 스크린샷 교체(fastlane/screenshots), 심사 연락처·메모 복사.
#          ko 스크린샷은 새 버전에 자동으로 따라오므로 건드리지 않는다.
#          여러 번 돌려도 같은 결과가 되도록 짰다.
# 심사 연락처는 버전마다 따로 저장돼서, 이전 버전에서 복사하지 않으면 비어 버린다.
require "spaceship"

ROOT = File.expand_path("..", __dir__)
VERSION = ARGV[1] or abort("새 버전 번호를 넘길 것")
PREV = ARGV[2]
IOS = Spaceship::ConnectAPI::Platform::IOS
# ko 에 올라간 순서와 같게 둔다
ORDER = %w[03_게임 06_부모대시보드 02_홈 01_프로필설정 07_결과]
SETS = { "APP_IPHONE_67" => "", "APP_IPAD_PRO_3GEN_129" => "iPad_" }
SHOT_DIR = { "en-US" => "en-US", "ja" => "ja" }

Spaceship::ConnectAPI.token = Spaceship::ConnectAPI::Token.create(
  key_id: ENV.fetch("ASC_KEY_ID"), issuer_id: ENV.fetch("ASC_ISSUER_ID"), filepath: ENV.fetch("ASC_KEY_PATH"))
app = Spaceship::ConnectAPI::App.find("kr.co.ottocraft.EveryDoMath")

def find_version(app, s)
  app.get_app_store_versions(filter: { versionString: s, platform: "IOS" }, includes: "build").first
end

def list_shots(v)
  v.get_app_store_version_localizations.each do |loc|
    loc.get_app_screenshot_sets.each do |set|
      puts "  #{loc.locale} #{set.screenshot_display_type} #{(set.app_screenshots || []).size}: " \
           "#{(set.app_screenshots || []).map(&:file_name).join(', ')}"
    end
  end
end

case ARGV[0]
when "prepare"
  abort("이전 버전 번호를 넘길 것") unless PREV
  prev = find_version(app, PREV)
  app.ensure_version!(VERSION, platform: IOS)
  v = find_version(app, VERSION)
  puts "버전 #{v.version_string} #{v.app_store_state} (이전 releaseType=#{prev.release_type})"
  v.update(attributes: { releaseType: prev.release_type }) if prev.release_type

  # 릴리스 노트
  v.get_app_store_version_localizations.each do |loc|
    path = "#{ROOT}/fastlane/metadata/#{loc.locale}/release_notes.txt"
    next puts("  #{loc.locale}: 노트 파일 없음 — 건너뜀") unless File.exist?(path)
    loc.update(attributes: { whatsNew: File.read(path).strip })
    puts "  #{loc.locale}: whatsNew #{File.read(path).strip.length}자"
  end

  puts "새 버전에 따라온 스크린샷:"
  list_shots(v)

  # en-US·ja 스크린샷: 있으면 지우고 새로 올린다
  v.get_app_store_version_localizations.each do |loc|
    dir = SHOT_DIR[loc.locale] or next
    SETS.each do |type, prefix|
      set = loc.get_app_screenshot_sets.find { |s| s.screenshot_display_type == type }
      set ||= loc.create_app_screenshot_set(attributes: { screenshotDisplayType: type })
      (set.app_screenshots || []).each(&:delete!)
      ORDER.each do |name|
        path = "#{ROOT}/fastlane/screenshots/#{dir}/#{prefix}#{name}.png"
        raise "없음: #{path}" unless File.exist?(path)
        set.upload_screenshot(path: path, wait_for_processing: true)
        puts "  ↑ #{loc.locale} #{type} #{prefix}#{name}"
      end
    end
  end

  # 심사 연락처는 버전마다 따로 저장된다 — 이전 버전에서 복사한다
  pd = prev.fetch_app_store_review_detail
  notes = File.read("#{ROOT}/fastlane/metadata/review/notes_en.txt").strip
  raise "심사 메모 #{notes.length}자 — 한도 4000" if notes.length > 4000
  attrs = {
    contactFirstName: pd.contact_first_name, contactLastName: pd.contact_last_name,
    contactPhone: pd.contact_phone, contactEmail: pd.contact_email,
    demoAccountRequired: pd.demo_account_required, notes: notes
  }
  rd = (v.fetch_app_store_review_detail rescue nil)
  if rd
    rd.update(attributes: attrs)
  else
    Spaceship::ConnectAPI.post_app_store_review_detail(app_store_version_id: v.id, attributes: attrs)
  end
  puts "심사 연락처 복사, 메모 #{notes.length}자"
  puts "최종 스크린샷:"
  list_shots(find_version(app, VERSION))

when "attach"
  v = find_version(app, VERSION)
  builds = Spaceship::ConnectAPI::Build.all(app_id: app.id, version: VERSION, sort: "-uploadedDate")
  builds.each { |b| puts "  빌드 #{b.version} #{b.processing_state}" }
  b = builds.find { |x| x.processing_state == "VALID" } or abort("처리 완료된 #{VERSION} 빌드가 아직 없다")
  v.select_build(build_id: b.id)
  puts "빌드 #{b.version} 연결"

when "submit"
  v = find_version(app, VERSION)
  abort("빌드가 연결되지 않았다") unless v.build
  sub = app.get_in_progress_review_submission(platform: IOS) || app.create_review_submission(platform: IOS)
  sub.add_app_store_version_to_review_items(app_store_version_id: v.id)
  sub.submit_for_review
  sleep 5
  puts "제출: #{sub.id} / 버전 상태 #{find_version(app, VERSION).app_store_state}"
end
