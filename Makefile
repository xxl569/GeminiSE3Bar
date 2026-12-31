ARCHS = arm64 arm64e
TARGET := iphone:clang:16.5:15.0
INSTALL_TARGET_PROCESSES = Gemini

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = GeminiSE3Bar

GeminiSE3Bar_FILES = GeminiSE3Bar.m
GeminiSE3Bar_CFLAGS = -fobjc-arc -Wno-deprecated-declarations -O2
GeminiSE3Bar_FRAMEWORKS = UIKit Foundation QuartzCore CoreGraphics

include $(THEOS_MAKE_PATH)/tweak.mk
