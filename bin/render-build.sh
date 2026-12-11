#!/usr/bin/env bash
# エラーが起きたら、その時点で処理を止める
set -o errexit

# Gemをインストールする
bundle install

# CSS・JavaScriptを本番用にまとめる
bundle exec rails assets:precompile

# 古いファイルを片付ける
bundle exec rails assets:clean
