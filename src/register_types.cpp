#include "keysound_stream.h"
#include "rhythm_chart.h"
#include "rhythm_playfield.h"

#include <gdextension_interface.h>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/defs.hpp>
#include <godot_cpp/godot.hpp>

using namespace godot;

static void initialize_rhythm_core(ModuleInitializationLevel p_level) {
	if (p_level != MODULE_INITIALIZATION_LEVEL_SCENE) {
		return;
	}
	GDREGISTER_CLASS(RhythmChart);
	GDREGISTER_CLASS(KeysoundStream);
	GDREGISTER_CLASS(KeysoundPlayback);
	GDREGISTER_CLASS(RhythmPlayfield);
}

static void uninitialize_rhythm_core(ModuleInitializationLevel p_level) {
}

extern "C" {
GDExtensionBool GDE_EXPORT rhythm_core_init(GDExtensionInterfaceGetProcAddress p_get_proc_address,
		const GDExtensionClassLibraryPtr p_library, GDExtensionInitialization *r_initialization) {
	GDExtensionBinding::InitObject init_obj(p_get_proc_address, p_library, r_initialization);
	init_obj.register_initializer(initialize_rhythm_core);
	init_obj.register_terminator(uninitialize_rhythm_core);
	init_obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return init_obj.init();
}
}
