#!/usr/bin/env ruby

file_path = 'app/services/protospace_checker_service.rb'
content = File.read(file_path)

# 置換パターン
replacements = [
  # ページ遷移後のsleep (click後)
  [/driver\.find_element\(:name, 'commit'\)\.click\n      sleep (\d+)/, "driver.find_element(:name, 'commit').click\n      wait_for_page_load"],

  # ログアウトリンククリック後のsleep
  [/logout_link\.click\n        sleep (\d+)/, "logout_link.click\n        wait_for_page_load"],

  # プロトタイプリンククリック後のsleep
  [/prototype_link\.click\n        sleep (\d+)/, "prototype_link.click\n        wait_for_page_load"],

  # driver.get()後のsleep
  [/driver\.get\((.*?)\)\n      sleep (\d+)/, "driver.get(\\1)\n      wait_for_page_load"],

  # driver.get()後のsleep (インデント8スペース)
  [/driver\.get\((.*?)\)\n        sleep (\d+)/, "driver.get(\\1)\n        wait_for_page_load"],

  # リンククリック後のsleep (一般)
  [/\.click\n        sleep (\d+)\n        (.*?)_url = driver\.current_url/, ".click\n        wait_for_page_load\n        \\2_url = driver.current_url"],

  # アラート受け入れ後のsleep
  [/alert\.accept\n          sleep (\d+)/, "alert.accept\n          wait_for_page_load(timeout: 5)"],

  # リダイレクト完了待ち
  [/# リダイレクト完了を待つ\n      sleep (\d+)/, "# リダイレクト完了を待つ\n      wait_for_page_load"],

  # コメント表示完了を待つ
  [/# コメント表示完了を待つ\n      sleep (\d+)/, "# コメント表示完了を待つ\n      wait_for_page_load"],

  # ページが完全に読み込まれるまで待機
  [/# ページが完全に読み込まれるまで待機\n      sleep (\d+)/, "# ページが完全に読み込まれるまで待機\n      wait_for_page_load"],

  # ウィンドウサイズ変更後のsleep
  [/driver\.manage\.window\.resize_to\((.*?)\)\n      sleep ([\d.]+)/, "driver.manage.window.resize_to(\\1)\n      wait_for_page_load(timeout: 2)"],

  # 要素取得のリトライ内のsleep
  [/rescue\n      sleep 1\n      driver\.find_element/, "rescue\n      wait_for_page_load(timeout: 2)\n      driver.find_element"],

  # 要素取得のリトライ内のsleep (インデント8)
  [/rescue\n        sleep 1\n        driver\.find_element/, "rescue\n        wait_for_page_load(timeout: 2)\n        driver.find_element"],

  # コメント投稿のbreak前のsleep
  [/driver\.find_element\(:name, 'commit'\)\.click\n          sleep (\d+)\n          break/, "driver.find_element(:name, 'commit').click\n          wait_for_page_load(timeout: 3)\n          break"],
]

# 順番に置換を実行
replacements.each do |pattern, replacement|
  content.gsub!(pattern, replacement)
end

# 残っているsleepをログ出力
remaining_sleeps = content.scan(/sleep \d+/)
if remaining_sleeps.any?
  puts "警告: 以下のsleepが残っています:"
  puts remaining_sleeps.uniq.join(", ")
  puts "\n残りのsleep箇所数: #{content.scan(/sleep \d+/).size}"
end

# ファイルに書き込み
File.write(file_path, content)
puts "置換完了: #{file_path}"
