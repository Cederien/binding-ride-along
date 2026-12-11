#include "PCH.h"

#include "src/Papyrus.h"
#include "src/RideAlong.h"

namespace
{
	void InitLogging()
	{
		auto path = SKSE::log::log_directory();
		if (!path) {
			return;
		}
		*path /= "BindingRideAlong.log"sv;
		auto sink = std::make_shared<spdlog::sinks::basic_file_sink_mt>(path->string(), true);
		auto log = std::make_shared<spdlog::logger>("global log"s, std::move(sink));
		log->set_level(spdlog::level::info);
		log->flush_on(spdlog::level::info);
		spdlog::set_default_logger(std::move(log));
		spdlog::set_pattern("[%H:%M:%S:%e] %v"s);
	}
}

SKSEPluginLoad(const SKSE::LoadInterface* a_skse)
{
	InitLogging();
	SKSE::Init(a_skse);  // this CommonLib build's Init does not touch logging
	logger::info("BindingRideAlong {} loading", PLUGIN_VERSION_STRING);

	RideAlong::InstallHooks();

	if (!SKSE::GetPapyrusInterface()->Register(RideAlong::Papyrus::Register)) {
		logger::error("papyrus registration failed");
	}

	SKSE::GetMessagingInterface()->RegisterListener([](SKSE::MessagingInterface::Message* a_msg) {
		switch (a_msg->type) {
		case SKSE::MessagingInterface::kDataLoaded:
			RideAlong::SetMainThread();
			break;
		case SKSE::MessagingInterface::kPreLoadGame:
		case SKSE::MessagingInterface::kNewGame:
			RideAlong::ClearAll();
			break;
		case SKSE::MessagingInterface::kPostLoadGame:
			RideAlong::OnGameLoaded();
			break;
		case SKSE::MessagingInterface::kSaveGame:
			RideAlong::OnSaving();
			break;
		default:
			break;
		}
	});

	return true;
}
