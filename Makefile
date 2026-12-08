TARGET := iphone:clang:latest:15.0
ARCHS = arm64
INSTALL_TARGET_PROCESSES = Telegram

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = LocalGramTweak

LocalGramTweak_FILES = Tweak.xm Sources/LocalStore.swift Sources/LocalSettingsViewController.swift Sources/TLWirePatcher.swift
LocalGramTweak_CFLAGS = -fobjc-arc
LocalGramTweak_SWIFTFLAGS = -swift-version 5
LocalGramTweak_FRAMEWORKS = UIKit Foundation

include $(THEOS_MAKE_PATH)/tweak.mk
