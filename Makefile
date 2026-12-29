APP = build/MyWidgets.app
EXT = $(APP)/Contents/PlugIns/MyWidgetsExtension.appex
DEST = $(HOME)/Applications/My Widgets.app
CERT := ClaudeTouchBar Local Signing
SIGN := $(shell security find-identity -p codesigning | grep -q "$(CERT)" && echo "$(CERT)" || echo -)
PB = /usr/libexec/PlistBuddy
# The Internships widget reads another app's file, so it is only built where that app has saved one.
EXTRA := $(shell [ -f "$(HOME)/Library/Application Support/InternshipWidget/widget.json" ] && echo -D INTERNSHIPS)
define plist
	$(PB) -c "Add :CFBundleIdentifier string $(2)" -c "Add :CFBundleExecutable string $(3)" -c "Add :CFBundleName string My Widgets" -c "Add :CFBundleDisplayName string My Widgets" -c "Add :CFBundlePackageType string $(4)" -c "Add :CFBundleShortVersionString string 0.1" -c "Add :CFBundleVersion string 40" -c "Add :LSMinimumSystemVersion string 14.0" -c "Add :CFBundleInfoDictionaryVersion string 6.0" -c "Add :CFBundleIconFile string AppIcon" -c "Add :NSCalendarsFullAccessUsageDescription string Shows your events on the Today and Next Up widgets." -c "Add :NSBluetoothAlwaysUsageDescription string Shows your headphone battery on the Battery widget." -c "Add :CFBundleSupportedPlatforms array" -c "Add :CFBundleSupportedPlatforms:0 string MacOSX" $(1) >/dev/null
endef
build:
	./private-widgetkit.sh build/private
	rm -rf $(APP)
	mkdir -p $(APP)/Contents/MacOS $(EXT)/Contents/MacOS
	$(call plist,$(APP)/Contents/Info.plist,dev.local.MyWidgets,MyWidgets,APPL)
	# No Dock icon when a tap on a timer opens it. The window brings the icon.
	$(PB) -c "Add :LSUIElement bool true" -c "Add :NSAppleEventsUsageDescription string Finds the cover of what is playing, for the Now Playing widget." -c "Add :NSAudioCaptureUsageDescription string Changes the volume of each app from the menu bar." -c "Add :CFBundleURLTypes array" -c "Add :CFBundleURLTypes:0 dict" -c "Add :CFBundleURLTypes:0:CFBundleURLName string dev.local.MyWidgets" -c "Add :CFBundleURLTypes:0:CFBundleURLSchemes array" -c "Add :CFBundleURLTypes:0:CFBundleURLSchemes:0 string mywidgets" $(APP)/Contents/Info.plist
	$(call plist,$(EXT)/Contents/Info.plist,dev.local.MyWidgets.Extension,MyWidgetsExtension,XPC!)
	$(PB) -c "Add :NSExtension:NSExtensionPointIdentifier string com.apple.widgetkit-extension" $(EXT)/Contents/Info.plist
	swiftc -O -target arm64-apple-macos14.0 -parse-as-library $(EXTRA) -F build/private $(filter-out Sources/Bundle.swift,$(wildcard Sources/*.swift)) -o $(APP)/Contents/MacOS/MyWidgets
	swiftc -O -target arm64-apple-macos14.0 -parse-as-library -application-extension -F build/private $(EXTRA) -module-name MyWidgetsExtension $(filter-out Sources/App.swift Sources/PhotoEditor.swift Sources/Player.swift Sources/Volume.swift,$(wildcard Sources/*.swift)) -Xlinker -e -Xlinker _NSExtensionMain -o $(EXT)/Contents/MacOS/MyWidgetsExtension
	mkdir -p $(APP)/Contents/Resources
	cp Resources/AppIcon.icns Resources/playing.js $(APP)/Contents/Resources/
	mkdir -p $(EXT)/Contents/Resources
	cp Resources/AppIcon.icns $(EXT)/Contents/Resources/
	cp -R Resources/mascot Resources/robot Resources/planets Resources/cookie $(EXT)/Contents/Resources/
	cp -R Resources/mascot Resources/robot Resources/planets Resources/cookie $(APP)/Contents/Resources/
	codesign --force --sign "$(SIGN)" --entitlements widget.entitlements $(EXT)
	codesign --force --sign "$(SIGN)" $(APP)
# Draws the app icon again, after a change to scripts/icon.swift.
icon:
	mkdir -p Resources build
	swiftc scripts/icon.swift -o build/icon
	build/icon build/AppIcon.iconset
	iconutil -c icns build/AppIcon.iconset -o Resources/AppIcon.icns
# Draws the README's moving pictures again. Needs Python with Pillow.
readme:
	./scripts/readme.sh
install: build
	mkdir -p $(HOME)/Applications
	rm -rf "$(DEST)"
	cp -R $(APP) "$(DEST)"
	# A widget process from the old copy would go on running without its files, and draw nothing.
	-pkill -x MyWidgetsExtension
	rm -rf $(APP)
	/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$(DEST)"
	pluginkit -a "$(DEST)/Contents/PlugIns/MyWidgetsExtension.appex"
.PHONY: build icon readme install
