#!/usr/bin/env python
# C++ 리듬 코어(GDExtension) 빌드.
#   리눅스:   scons platform=linux target=template_debug
#   윈도우:   scons platform=windows target=template_debug   (MSVC)
#            scons platform=windows use_mingw=yes target=template_debug   (MinGW)
#   릴리스:   target=template_release
# FMOD Engine(2.04) 헤더와 런타임은 extern/fmod 에 있다. 빌드하면 런타임을 bin/ 으로 복사한다.

env = SConscript("extern/godot-cpp/SConstruct")
env.Append(CPPPATH=["src/", "extern/fmod/inc"])
sources = Glob("src/*.cpp")

if env["platform"] == "windows":
    fmod_runtime = "extern/fmod/lib/windows/fmod.dll"
    # C API만 쓰므로 MSVC용 가져오기 라이브러리를 MinGW에서도 그대로 링크할 수 있다
    env.Append(LIBS=[File("extern/fmod/lib/windows/fmod_vc.lib"), "winmm"])
elif env["platform"] == "linux":
    fmod_runtime = "extern/fmod/lib/linux/libfmod.so.15"
    env.Append(LIBS=[File(fmod_runtime)])
    # bin/ 안의 libfmod.so.15 를 찾도록
    env.Append(LINKFLAGS=["-Wl,-rpath,'$$ORIGIN'"])
else:
    print("FMOD 라이브러리는 linux, windows 용만 있습니다.")
    Exit(1)

import os

shlib_prefix = "" if env.get("SHLIBPREFIX", "") == "lib" else "lib"
library = env.SharedLibrary(
    "bin/{}rhythm_core{}{}".format(shlib_prefix, env["suffix"], env["SHLIBSUFFIX"]),
    source=sources,
)
if not os.path.exists(os.path.join("bin", os.path.basename(fmod_runtime))):
    runtime = env.Install("bin", fmod_runtime)
    Default(library, runtime)
else:
    Default(library)
