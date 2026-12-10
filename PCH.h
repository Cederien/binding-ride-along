#pragma once

// Required by add_commonlibsse_plugin.

#include "RE/Skyrim.h"
#include "SKSE/SKSE.h"

#include <spdlog/sinks/basic_file_sink.h>

#ifdef GetObject
#	undef GetObject
#endif

using namespace std::literals;

namespace logger = SKSE::log;
