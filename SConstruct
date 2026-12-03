#!/usr/bin/env python
# C++ 리듬 코어(GDExtension) 빌드.
#   리눅스:   scons platform=linux target=template_debug
#   윈도우:   scons platform=windows target=template_debug   (MSVC)
#            scons platform=windows use_mingw=yes target=template_debug   (MinGW)
#   릴리스:   target=template_release

env = SConscript("extern/godot-cpp/SConstruct")
env.Append(CPPPATH=["src/"])
sources = Glob("src/*.cpp")

library = env.SharedLibrary(
    "bin/rhythm_core{}{}".format(env["suffix"], env["SHLIBSUFFIX"]),
    source=sources,
)
Default(library)
