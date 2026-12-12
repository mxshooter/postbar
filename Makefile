.PHONY: app run test snapshots icon clean

app:
	./scripts/build-app.sh

run: app
	open releases/Postbar.app

test:
	swift test

snapshots:
	swift run Postbar --snapshot docs/screenshots

icon:
	swift scripts/make-icon.swift Resources/AppIcon.icns

clean:
	rm -rf .build releases/Postbar.app
