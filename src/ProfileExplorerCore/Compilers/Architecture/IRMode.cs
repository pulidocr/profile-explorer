// Copyright (c) Microsoft Corporation.
// Licensed under the MIT license.
using System.Reflection.PortableExecutable;

namespace ProfileExplorer.Core.Compilers.Architecture;

public enum IRMode {
  Default,
  x86_64,
  ARM64
}

public static class IRModeExtensions {
  /// <summary>
  /// Converts a PE Machine architecture to the corresponding IRMode.
  /// </summary>
  public static IRMode FromMachineArchitecture(Machine architecture) {
    return architecture switch {
      Machine.Arm64 => IRMode.ARM64,
      Machine.Arm   => IRMode.ARM64,
      _             => IRMode.x86_64
    };
  }
}