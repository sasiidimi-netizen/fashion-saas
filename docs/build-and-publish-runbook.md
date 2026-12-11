# Queueing a build and publishing the APK link

Written 2026-12-12 after hitting the broken Codemagic page twice. Follow it exactly; every step
below has failed at least once when done another way.

## 1. Bump the version first

    cd /downloads/fashion-saas
    sed -i 's/^version: 2\.17\.6+86/version: 2.17.7+87/' simple_app/pubspec.yaml
    sed -i 's/^const int kBuildCode = 86;/const int kBuildCode = 87;/' simple_app/lib/api.dart
    git add simple_app/pubspec.yaml simple_app/lib/api.dart && git commit -m "2.17.7+87"

The APK reports this version; without the bump two builds look identical and the seller cannot tell
which one he installed.

## 2. Push main

    git push "https://x-access-token:$(cat /downloads/keys/gh-token)@github.com/sasiidimi-netizen/fashion-saas.git" HEAD:main

Never report pushed without seeing the command succeed.

## 3. Queue the build in the browser

    tools cloud_browser_scheduler acquire --config config-a \
      --task-description "queue build" --url "https://codemagic.io/apps" --json

Then, on that lease:

1. `read-page --format ax` and find the button `Start new build` on the fashion-saas row.
2. `click` it. The dialog opens with branch `main` already selected. The branch picker itself says
   "Loading branches" forever; that is broken app-wide and does not block the build, because main is
   preselected. Do not try to fix it and do not touch the picker.
3. `read-page` again and click the `Start new build` button inside the dialog (the one near the
   workflow "Shopmate release APK"), not the one on the page behind it.
4. `read-page --format text` and confirm: a new build URL, `Branch: main`, the commit you just
   pushed, and a status. `waiting for a machine` means it is queued properly.

The app page `https://codemagic.io/app/<app-id>` renders blank white; do not use it. The
Applications list is the route that works.

## 4. Watch it without polling the site

    curl -s https://api.github.com/repos/sasiidimi-netizen/fashion-seller-app-downloads/releases/latest | jq -r '.tag_name, .published_at'

A new tag means the build signed. A machine build takes about 9 minutes after it leaves the queue.
Schedule one wake for that rather than refreshing the Codemagic page.

## 5. Publish the APK to its own CDN branch

    mkdir -p /tmp/apk2177 && cd /tmp/apk2177
    curl -sL -o shopmate.apk https://github.com/sasiidimi-netizen/fashion-seller-app-downloads/releases/latest/download/shopmate.apk
    sha256sum shopmate.apk
    unzip -p shopmate.apk AndroidManifest.xml | strings -el | grep -E '^2\.17\.[0-9]$'
    echo 'shopmate 2.17.7' > index.html
    CLOUDFLARE_API_TOKEN=$(cat /downloads/keys/cf-token) \
    CLOUDFLARE_ACCOUNT_ID=d6936e3d129822219195251bf52ce62d \
    node /downloads/shopmate-workers/node_modules/wrangler/wrangler-dist/cli.js pages deploy /tmp/apk2177 \
      --project-name shopmate-preview --branch apk-2177 --commit-dirty=true

## 6. Verify before reporting

    curl -s -o /tmp/dl.apk -w 'status=%{http_code} type=%{content_type} size=%{size_download}\n' \
      https://apk-2177.shopmate-preview.pages.dev/shopmate.apk
    sha256sum /tmp/dl.apk /tmp/apk2177/shopmate.apk

Both hashes must match, status 200, and the content type must be
`application/vnd.android.package-archive`. Then report the link, size and sha256.

The versionName can be read from the APK's manifest as above. versionCode is a binary field and is
not readable on this box without aapt, so state it from pubspec and say so.

## 7. Preview deploys (web) are a separate job

    cd /tmp/wt-web && git fetch <remote> web-premium && git checkout --detach FETCH_HEAD && cd web
    npm run build
    CLOUDFLARE_API_TOKEN=... CLOUDFLARE_ACCOUNT_ID=... node .../wrangler-dist/cli.js pages deploy dist \
      --project-name shopmate-app --branch preview --commit-dirty=true

Preview branch only. Never the production branch.
