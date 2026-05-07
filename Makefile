SCHEME := ClaudeIsland
CONFIG := Debug
DERIVED_DATA := $(shell xcodebuild -showBuildSettings -scheme $(SCHEME) 2>/dev/null | grep BUILD_DIR | head -1 | sed 's/.*= //')
ifeq ($(DERIVED_DATA),)
	DERIVED_DATA := $(HOME)/Library/Developer/Xcode/DerivedData/ClaudeIsland-*/Build/Products
endif
APP := $(wildcard $(DERIVED_DATA)/$(CONFIG)/Vibe\ Notch.app)
SIGN_FLAGS := CODE_SIGN_IDENTITY="" CODE_SIGNING_ALLOWED=NO ONLY_ACTIVE_ARCH=YES

.PHONY: build run debug release clean nuke reset help

help: ## 显示帮助
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' Makefile | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-12s\033[0m %s\n", $$1, $$2}'

build: ## Debug 构建（跳过签名）
	xcodebuild -scheme $(SCHEME) -configuration $(CONFIG) build $(SIGN_FLAGS) 2>&1 | grep -E '^\*\*|error:|warning:' | grep -v 'xcodebuild' | grep -v 'Code Signing'

run: build ## 构建并启动 App
	@echo "Starting $(APP)..."
	@open "$(APP)"

debug: ## 构建、启动并查看日志
	xcodebuild -scheme $(SCHEME) -configuration $(CONFIG) build $(SIGN_FLAGS) 2>&1 | tail -3
	@echo "Starting and tailing logs..."
	@open "$(APP)" 2>/dev/null || true
	@sleep 1
	@clear
	@log stream --predicate 'subsystem BEGINSWITH "com.claudeisland"' --level debug

release: ## Release 构建（调用 scripts/build.sh）
	bash scripts/build.sh

clean: ## 清理构建产物
	xcodebuild -scheme $(SCHEME) clean
	rm -rf build

nuke: ## 深度清理（含 DerivedData）
	xcodebuild -scheme $(SCHEME) clean
	rm -rf build
	rm -rf $(HOME)/Library/Developer/Xcode/DerivedData/ClaudeIsland-*

reset: nuke build ## 完全重建

hooks-install: ## 安装 hooks 和 skill
	@open "$(APP)" 2>/dev/null || true
	@sleep 2
	@echo "Checking hooks..."
	@ls ~/.claude/hooks/claude-island-state.py 2>/dev/null && echo "  hooks: OK" || echo "  hooks: MISSING (app may still be starting)"
	@ls ~/.claude/skills/tool-audit.md 2>/dev/null && echo "  skill: OK" || echo "  skill: MISSING (app may still be starting)"

hooks-uninstall: ## 卸载 hooks
	@rm -f ~/.claude/hooks/claude-island-state.py
	@rm -f ~/.claude/skills/tool-audit.md
	@echo "Hooks and skill removed"

log: ## 查看 App 日志
	@log stream --predicate 'subsystem BEGINSWITH "com.claudeisland"' --level debug

status: ## 检查项目状态
	@echo "Branch:   $$(git branch --show-current)"
	@echo "Commits:  $$(git rev-list --count HEAD ^main) ahead of main"
	@echo "Files:    $$(find ClaudeIsland -name '*.swift' | wc -l) swift files"
	@echo "App:      $(APP)"
	@echo "Hooks:    $$(ls ~/.claude/hooks/claude-island-state.py 2>/dev/null && echo installed || echo not installed)"
	@echo "Skill:    $$(ls ~/.claude/skills/tool-audit.md 2>/dev/null && echo installed || echo not installed)"
