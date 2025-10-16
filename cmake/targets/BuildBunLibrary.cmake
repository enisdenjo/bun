#  Build Bun as a Shared Library
#
# This creates libbun.so/libbun.dylib/bun.dll alongside the existing executable target

optionx(BUILD_BUN_LIBRARY BOOL "Build Bun as a shared library" DEFAULT OFF)

# NOTE: Library build currently blocked on macOS with LLVM 19 due to libc++ bug
# Error: __outer_iterator/__inner_iterator redeclared with public access in lazy_split_view.h
# This is a known LLVM bug fixed in newer versions
# Workaround: Use LLVM 18 or LLVM 20+ when available
# To enable: cmake -DBUILD_BUN_LIBRARY=ON ...

if(NOT BUILD_BUN_LIBRARY)
  return()
endif()

message(STATUS "Configuring Bun library build")

# Library name
if(DEBUG)
  set(bunlib bun-lib-debug)
else()
  set(bunlib bun-lib)
endif()

# Shared library output
set(BUN_LIBRARY_OUTPUT ${BUILD_PATH}/${CMAKE_SHARED_LIBRARY_PREFIX}${bunlib}${CMAKE_SHARED_LIBRARY_SUFFIX})

# Create the shared library target
# We link against the same object files as the executable
add_library(${bunlib} SHARED ${BUN_CPP_SOURCES})

# Set the same properties as the executable
set_target_properties(${bunlib} PROPERTIES
  CXX_STANDARD 23
  CXX_STANDARD_REQUIRED YES
  CXX_EXTENSIONS YES
  CXX_VISIBILITY_PRESET default # Shared libraries need default visibility
  C_STANDARD 17
  C_STANDARD_REQUIRED YES
  VISIBILITY_INLINES_HIDDEN NO # Need to export for shared library
  OUTPUT_NAME ${bunlib}
)

# Copy compile/link settings from the executable target ${bun}
# But filter out options that are incompatible with shared libraries
target_compile_definitions(${bunlib} PRIVATE
  $<TARGET_PROPERTY:${bun},COMPILE_DEFINITIONS>
  _LIBCPP_ENABLE_CXX20_REMOVED_FEATURES  # Workaround for libc++ C++23 ranges bug
)
target_include_directories(${bunlib} PRIVATE $<TARGET_PROPERTY:${bun},INCLUDE_DIRECTORIES>)

# Don't copy ALL compile options - just copy the essential ones we need
# The executable uses -fno-pic which is incompatible with shared libraries
# Instead, set the minimal required flags for the library
target_compile_options(${bunlib} PRIVATE
  -fPIC  # Required for shared library
  -fno-exceptions
  -fno-rtti
  # Note: Not using -Werror for library build to avoid system library incompatibilities
  -Wno-nullability-completeness
  -Wno-c++23-lambda-attributes
  -Wno-unused-function
  -Wno-undefined-var-template  # JSC templates are instantiated in other translation units
  # Workaround for LLVM 19 libc++ C++23 ranges bug
  -Wno-error
  -Wno-mismatched-tags
)

# Don't copy link options from executable as they may be incompatible with shared libs
# Shared libraries need different linker flags than executables

# Link the Zig object file
target_link_libraries(${bunlib} PRIVATE ${BUN_ZIG_OUTPUT})

# Link against the same libraries as the executable
target_link_libraries(${bunlib} PRIVATE $<TARGET_PROPERTY:${bun},LINK_LIBRARIES>)

# Make the library depend on the executable target to ensure proper build order
add_dependencies(${bunlib} ${bun})

# Install the library and header
install(TARGETS ${bunlib}
  LIBRARY DESTINATION lib
  ARCHIVE DESTINATION lib
  RUNTIME DESTINATION bin
)

install(FILES ${CWD}/src/bun_api.h DESTINATION include)

message(STATUS "Bun library target configured: ${bunlib}")
