# Distributed under the OSI-approved BSD 3-Clause License.  See accompanying
# file LICENSE.rst or https://cmake.org/licensing for details.

cmake_minimum_required(VERSION ${CMAKE_VERSION}) # this file comes with cmake

# If CMAKE_DISABLE_SOURCE_CHANGES is set to true and the source directory is an
# existing directory in our source tree, calling file(MAKE_DIRECTORY) on it
# would cause a fatal error, even though it would be a no-op.
if(NOT EXISTS "C:/Users/ayed/.gemini/antigravity/scratch/jomla_jo/windows/out/build/x64-debug/pdfium-src")
  file(MAKE_DIRECTORY "C:/Users/ayed/.gemini/antigravity/scratch/jomla_jo/windows/out/build/x64-debug/pdfium-src")
endif()
file(MAKE_DIRECTORY
  "C:/Users/ayed/.gemini/antigravity/scratch/jomla_jo/windows/out/build/x64-debug/pdfium-build"
  "C:/Users/ayed/.gemini/antigravity/scratch/jomla_jo/windows/out/build/x64-debug/pdfium-download/pdfium-download-prefix"
  "C:/Users/ayed/.gemini/antigravity/scratch/jomla_jo/windows/out/build/x64-debug/pdfium-download/pdfium-download-prefix/tmp"
  "C:/Users/ayed/.gemini/antigravity/scratch/jomla_jo/windows/out/build/x64-debug/pdfium-download/pdfium-download-prefix/src/pdfium-download-stamp"
  "C:/Users/ayed/.gemini/antigravity/scratch/jomla_jo/windows/out/build/x64-debug/pdfium-download/pdfium-download-prefix/src"
  "C:/Users/ayed/.gemini/antigravity/scratch/jomla_jo/windows/out/build/x64-debug/pdfium-download/pdfium-download-prefix/src/pdfium-download-stamp"
)

set(configSubDirs )
foreach(subDir IN LISTS configSubDirs)
    file(MAKE_DIRECTORY "C:/Users/ayed/.gemini/antigravity/scratch/jomla_jo/windows/out/build/x64-debug/pdfium-download/pdfium-download-prefix/src/pdfium-download-stamp/${subDir}")
endforeach()
if(cfgdir)
  file(MAKE_DIRECTORY "C:/Users/ayed/.gemini/antigravity/scratch/jomla_jo/windows/out/build/x64-debug/pdfium-download/pdfium-download-prefix/src/pdfium-download-stamp${cfgdir}") # cfgdir has leading slash
endif()
