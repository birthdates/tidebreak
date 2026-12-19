LUA ?= lua

.PHONY: run demo test bench clean

run:
	$(LUA) src/main.lua

demo:
	$(LUA) src/main.lua --demo

test:
	$(LUA) tests/run_tests.lua

bench:
	$(LUA) bench/bench.lua

clean:
	rm -f *.tmp *.log
