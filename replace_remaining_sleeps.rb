#!/usr/bin/env ruby

file_path = 'app/services/protospace_checker_service.rb'
content = File.read(file_path)

# 残りのsleepを置換
replacements = [
  # リンククリック後のsleep + URL確認パターン
  [/\.click\n        sleep 2\n        if driver\.current_url\.match/, ".click\n        wait_for_page_load\n        if driver.current_url.match"],

  [/\.click\n        sleep 2\n        unless driver\.current_url\.match/, ".click\n        wait_for_page_load\n        unless driver.current_url.match"],

  [/\.click\n        sleep 2\n      rescue/, ".click\n        wait_for_page_load\n      rescue"],

  # prototype_link.click後のsleep 2
  [/prototype_link\.click\n          sleep 2\n          detail_url/, "prototype_link.click\n          wait_for_page_load\n          detail_url"],

  # edit_link.click後のsleep 2
  [/edit_link\.click\n        sleep 2\n\n        current_url/, "edit_link.click\n        wait_for_page_load\n\n        current_url"],

  # delete_link.click後のsleep 1 (アラート前)
  [/delete_link\.click\n        sleep 1\n\n        # アラートを受け入れる/, "delete_link.click\n        # JavaScriptのアラートが表示されるのを待つ\n        sleep 0.5  # アラート表示待ち（短時間）\n\n        # アラートを受け入れる"],

  # コメント投稿後のsleep 3
  [/driver\.find_element\(:name, 'commit'\)\.click\n          sleep 3\n          comment_submitted/, "driver.find_element(:name, 'commit').click\n          wait_for_page_load(timeout: 5)\n          comment_submitted"],

  # スクリーンショット撮影前のdriver.get()後のsleep
  [/driver\.get\("\#\{base_url\}\/users\/sign_in"\)\n          sleep 2\n          set_element_value/, 'driver.get("#{base_url}/users/sign_in")' + "\n          wait_for_page_load\n          set_element_value"],

  [/driver\.find_element\(:name, 'commit'\)\.click\n          sleep 2\n\n          driver\.get/, "driver.find_element(:name, 'commit').click\n          wait_for_page_load\n\n          driver.get"],

  [/driver\.get\(@posted_prototype\[:detail_url\]\)\n          sleep 2\n          capture_screenshot/, "driver.get(@posted_prototype[:detail_url])\n          wait_for_page_load\n          capture_screenshot"],
]

# 順番に置換を実行
replacements.each do |pattern, replacement|
  content.gsub!(pattern, replacement)
end

# 残っているsleepをログ出力
remaining_sleeps = content.scan(/sleep \d+/)
remaining_count = remaining_sleeps.size

# sleep 0.5は意図的に残す（プロセス待機用）
intentional_sleeps = content.scan(/sleep 0\.5/).size

puts "置換完了!"
puts "残りのsleep: #{remaining_count}箇所"
puts "  - sleep 0.5 (意図的): #{intentional_sleeps}箇所"
puts "  - その他: #{remaining_count - intentional_sleeps}箇所"

if remaining_count - intentional_sleeps > 0
  puts "\n警告: 以下のsleepが残っています:"
  lines = content.split("\n")
  lines.each_with_index do |line, index|
    if line =~ /sleep \d+/ && line !~ /sleep 0\.5/
      puts "  行#{index + 1}: #{line.strip}"
    end
  end
end

# ファイルに書き込み
File.write(file_path, content)
puts "\nファイル更新完了: #{file_path}"
