# タイムアウト機能リファクタリング進捗メモ

## 作業概要
Geminiが作成したタイムアウト機能が微妙なので、sleepを使用しない最適なタイムアウト機能に修正する作業

## ブランチ
`タイムアウト機能`

## 対象ファイル
`app/services/protospace_checker_service.rb`

## 発見した問題点

### 1. setup_driverメソッドのバグ（line 367-420）
- **Line 373**: ドライバー初期化**前**に`@wait.until`を呼び出している（これは動かない）
- **Line 415**: エラー時に`sleep 2`を使用している

### 2. 大量のsleep使用（100箇所以上）
以下の箇所でsleepが使用されている：
- Line 415, 433, 448, 913, 923, 932, 1003, 1034, 1062, 1116, 1176, 1309, 1327, 1370, 1390, 1399, 1456, 1475, 1482, 1600, 1608, 1613, 1626, 1642, 1686, 1719, 1775, 1808, 1841, 1881, 1892, 1904, 1909, 1925, 1931, 1947, 1952, 1955, 1968, 1974, 1979, 1982, 1994, 2000, 2009, 2019, 2080, 2087, 2100, 2138, 2155, 2191, 2203, 2214, 2219, 2224, 2254, 2264, 2314, 2317, 2331, 2334, 2345, 2351, 2369, 2373, 2384, 2393, 2404, 2407, 2418, 2424, 2455, 2458, 2494, 2497, 2560, 2568, 2590, 2599, 2607, 2615, 2623, 2649, 2654, 2659, 2689, 2721, 2727, 2732, 2736, 2750, 2766, 2822, 2924, 2931, 2938, 2947, 2964, 2984, 2992, 3003, 3007, 3010, 3029, 3047
- **Line 2750, 2766**: `set_element_value_with_retry`メソッド内でもsleep使用
- **Line 2766**: `wait_for_element`メソッド内でもsleep使用

### 3. implicit_waitとexplicit waitの混在
- Line 410, 418: `implicit_wait = 10`を設定
- Line 16, 177, 181など: `@wait.until`を使用
- 一貫性のない待機処理

## 実装すべき解決策

### 1. setup_driverメソッドの修正
```ruby
def setup_driver
  # Line 373の誤った@wait.until呼び出しを削除
  # Line 415のsleepをプロセス終了待機ロジックに置き換え
  # ドライバー初期化後に@waitオブジェクトを再作成
  # リトライロジックを追加（max_retries = 3）
end
```

### 2. 汎用的な待機メソッドを追加
以下のヘルパーメソッドをprivateセクションに追加する：

```ruby
# ページ読み込み完了を待機
def wait_for_page_load(timeout: 10)
  @wait.until { driver.execute_script("return document.readyState") == "complete" }
end

# 要素が表示されるまで待機
def wait_for_element_visible(locator_type, locator_value, timeout: 10)
  wait = Selenium::WebDriver::Wait.new(timeout: timeout)
  wait.until { driver.find_element(locator_type, locator_value).displayed? }
end

# 要素がクリック可能になるまで待機
def wait_for_element_clickable(locator_type, locator_value, timeout: 10)
  wait = Selenium::WebDriver::Wait.new(timeout: timeout)
  wait.until do
    element = driver.find_element(locator_type, locator_value)
    element.displayed? && element.enabled?
  end
end

# URL変更を待機
def wait_for_url_change(old_url, timeout: 10)
  wait = Selenium::WebDriver::Wait.new(timeout: timeout)
  wait.until { driver.current_url != old_url }
end

# 要素が消えるまで待機
def wait_for_element_invisible(locator_type, locator_value, timeout: 10)
  wait = Selenium::WebDriver::Wait.new(timeout: timeout)
  wait.until { !driver.find_elements(locator_type, locator_value).any? }
end
```

### 3. set_element_value_with_retryの修正（Line 2743-2756）
```ruby
def set_element_value_with_retry(element_id, value, max_retries: 3)
  retries = 0
  begin
    # 要素が利用可能になるまで待機
    @wait.until { driver.find_element(:id, element_id) }
    driver.execute_script("document.getElementById('#{element_id}').value = '#{value}';")
  rescue => e
    if retries < max_retries
      retries += 1
      retry
    else
      raise e
    end
  end
end
```

### 4. wait_for_elementの修正（Line 2759-2772）
```ruby
def wait_for_element(selector_type, selector_value, timeout: 10)
  wait = Selenium::WebDriver::Wait.new(timeout: timeout)
  wait.until { driver.find_element(selector_type, selector_value) }
end
```

### 5. sleepの置き換えパターン

#### パターンA: ページ遷移後のsleep
```ruby
# 修正前
driver.get("#{base_url}/users/sign_up")
sleep 2

# 修正後
driver.get("#{base_url}/users/sign_up")
wait_for_page_load
```

#### パターンB: クリック後のsleep
```ruby
# 修正前
driver.find_element(:name, 'commit').click
sleep 2

# 修正後
old_url = driver.current_url
driver.find_element(:name, 'commit').click
wait_for_url_change(old_url)
# またはページが同じ場合
wait_for_page_load
```

#### パターンC: 要素表示待機
```ruby
# 修正前
driver.get(base_url)
sleep 2
logout_link = driver.find_element(:link_text, 'ログアウト')

# 修正後
driver.get(base_url)
wait_for_element_visible(:link_text, 'ログアウト')
logout_link = driver.find_element(:link_text, 'ログアウト')
```

## 作業の進め方

1. ✅ 現在のタイムアウト実装を確認・分析（完了）
2. ✅ sleepの使用箇所と目的を特定（完了）
3. ✅ 最適なタイムアウト機能を設計（完了）
4. 🔄 sleepを使わない待機処理に置き換え（進行中 - 10/105箇所完了）
5. ⏳ コードをテスト・検証（未着手）

## 次回作業開始時の指示

次のClaude セッションで以下のように指示してください：

「TIMEOUT_REFACTORING_PROGRESS.mdを読んで、タイムアウト機能のリファクタリングの続きをお願いします」

## 注意事項

- ファイルが大きい（48972トークン）ので、全体を一度に読み込めない
- offset/limit パラメータを使って部分的に読み込む必要がある
- 100箇所以上のsleepがあるため、段階的に修正していく
- 各修正後に動作確認が望ましい

## 補足情報

- 現在のブランチ: `タイムアウト機能`
- メインブランチ: `main`
- Git status: `M app/services/protospace_checker_service.rb`
- SeleniumのWaitオブジェクトはLine 16で初期化: `@wait = Selenium::WebDriver::Wait.new(timeout: 10)`

## 実装完了内容（2025-10-31セッション）

### 1. 汎用的な待機メソッドの追加（Line 2742-2788）
以下のメソッドをprivateセクションに追加：
- `wait_for_page_load(timeout: 10)` - ページ読み込み完了を待機
- `wait_for_element_visible(locator_type, locator_value, timeout: 10)` - 要素が表示されるまで待機
- `wait_for_element_clickable(locator_type, locator_value, timeout: 10)` - 要素がクリック可能になるまで待機
- `wait_for_url_change(old_url, timeout: 10)` - URL変更を待機
- `wait_for_element_invisible(locator_type, locator_value, timeout: 10)` - 要素が消えるまで待機

### 2. setup_driverメソッドの修正（Line 367-433）
- ❌ Line 373の誤った`@wait.until`呼び出しを削除（ドライバー初期化前の呼び出しバグ）
- ✅ Line 415の`sleep 2`をプロセス終了待機ポーリングに改善
- ✅ ドライバー初期化後にLine 415で`@wait`オブジェクトを再作成
- ✅ リトライロジックを追加（max_retries = 3）

### 3. 既存ヘルパーメソッドの修正
#### set_element_value_with_retry（Line 2793-2808）
- ❌ Line 2800の`sleep 1`を削除
- ✅ 要素が利用可能になるまで`@wait.until`で待機するように変更

#### wait_for_element（Line 2811-2814）
- ❌ Line 2816の`sleep 1`とリトライロジックを削除
- ✅ シンプルな`@wait.until`実装に変更

### 4. 主要メソッドのsleep置き換え（10箇所）
#### run_check_1_011（ユーザー新規登録）- 2箇所
- Line 446: `driver.get() + sleep 2` → `wait_for_page_load()`
- Line 462: `click + sleep 3` → `wait_for_url_change(old_url)`

#### run_check_2_001（投稿ページ遷移）- 3箇所
- Line 927: `driver.get() + sleep 2` → `wait_for_page_load()`
- Line 938: `click + sleep 3` → `wait_for_url_change(old_url)`
- Line 950: `click + sleep 2` → `wait_for_url_change(old_url)` + `wait_for_element_clickable`追加

#### login_with_registered_user（ヘルパーメソッド）- 2箇所
- Line 2739: `driver.get() + sleep 2` → `wait_for_page_load()`
- Line 2746: `click + sleep 2` → `wait_for_url_change(old_url)`

#### logout_if_needed（ヘルパーメソッド）- 2箇所
- Line 2750: `driver.get() + sleep 1` → `wait_for_page_load()`
- Line 2756: `click + sleep 2` → `wait_for_url_change(old_url)` + `wait_for_element_visible`追加

### 5. 進捗サマリー
- ✅ 汎用的な待機メソッド5つを実装
- ✅ 重要なバグ修正（setup_driverの初期化前呼び出し）
- ✅ sleepを10箇所修正（105箇所中）
- ⏳ 残りのsleep: 95箇所

## 次のステップ

### 残りのsleep修正戦略
1. **優先度高**: 頻繁に使用されるチェックメソッド（run_check_*）
2. **優先度中**: スクリーンショット関連メソッド（take_full_page_screenshot等）
3. **優先度低**: エラーハンドリング内のsleep

### 修正が必要な主な箇所
- 48箇所の`driver.get()`直後のsleep
- 約40箇所のクリック後のsleep
- スクリーンショット撮影時のsleep（Line 2822など）

### 推奨アプローチ
1. セクションごとに修正（セクション1: ユーザー機能、セクション2: 投稿機能、等）
2. 各セクション修正後に動作確認
3. 問題があれば該当セクションのみロールバック可能
