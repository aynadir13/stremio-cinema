// Windows single-file launcher: payload.zip is an embedded managed resource.
// Only the launcher uses .NET Framework (included in Windows 11). The
// application UI continues to run in the native SDL2/OpenGL C executable.
// No system-wide Cygwin installer, registry edits or administrator access.
using System;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Security.Cryptography;
using System.Diagnostics;
using System.Threading;
using System.Windows.Forms;

internal static class WindowsPortableLauncher {
  private static string Root {
    get {
      string path = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
      return Path.Combine(path, "StremioCinemaPortable");
    }
  }

  [STAThread]
  private static void Main() {
    try { Run(); }
    catch (Exception ex) {
      MessageBox.Show(ex.Message, "Stremio Cinema - Launch Error", MessageBoxButtons.OK, MessageBoxIcon.Error);
    }
  }

  private static string HashFile(string path) {
    using (SHA256 h = SHA256.Create())
    using (FileStream f = File.OpenRead(path)) {
      return BitConverter.ToString(h.ComputeHash(f)).Replace("-", "");
    }
  }

  private static string CygPath(string tool, string winPath, string pathEnv) {
    ProcessStartInfo p = new ProcessStartInfo(tool);
    p.Arguments = "-u \"" + winPath.Replace("\"","") + "\"";
    p.UseShellExecute = false;
    p.CreateNoWindow = true;
    p.RedirectStandardOutput = true;
    p.RedirectStandardError = true;
    p.EnvironmentVariables["PATH"] = pathEnv;
    using (Process child = Process.Start(p)) {
      string output = child.StandardOutput.ReadToEnd().Trim();
      string errors = child.StandardError.ReadToEnd();
      child.WaitForExit();
      if (child.ExitCode != 0 || output.Length == 0) throw new Exception("cygpath failed: " + errors);
      return output;
    }
  }

  private static ProcessStartInfo ProcessInfo(string file, string cwd, string bin, string home, string xkb, string fontconfig) {
    ProcessStartInfo p = new ProcessStartInfo(file);
    p.WorkingDirectory = cwd;
    p.UseShellExecute = false;
    p.EnvironmentVariables["PATH"] = bin + ";" + Environment.GetEnvironmentVariable("PATH");
    p.EnvironmentVariables["HOME"] = home;
    p.EnvironmentVariables["DISPLAY"] = ":17";
    p.EnvironmentVariables["SB_SHOW"] = "1";
    p.EnvironmentVariables["SB_WINDOW"] = "1280x720";
    p.EnvironmentVariables["SB_RES"] = "720";
    p.EnvironmentVariables["SB_REAL_VIDEO"] = "0";
    p.EnvironmentVariables["SB_ASSETS"] = "assets";
    p.EnvironmentVariables["SDL_VIDEODRIVER"] = "x11";
    p.EnvironmentVariables["XKB_CONFIG_ROOT"] = xkb;
    p.EnvironmentVariables["FONTCONFIG_PATH"] = fontconfig;
    return p;
  }

  private static void Run() {
    Directory.CreateDirectory(Root);
    string app = Path.Combine(Root, "app");
    string archive = Path.Combine(Root, "payload.zip");
    string versionFile = Path.Combine(Root, "payload.hash");

    // Embedded archive is extracted once per build, never from the web.
    using (Stream src = Assembly.GetExecutingAssembly().GetManifestResourceStream("Payload.zip")) {
      if (src == null) throw new Exception("Embedded application data is missing from this EXE.");
      using (FileStream dest = File.Create(archive)) src.CopyTo(dest);
    }
    string hash = HashFile(archive);
    string current = File.Exists(versionFile) ? File.ReadAllText(versionFile).Trim() : "";
    if (!String.Equals(current, hash, StringComparison.OrdinalIgnoreCase) || !File.Exists(Path.Combine(app, "bin", "StremioCinema.exe"))) {
      string staging = Path.Combine(Root, "app.new");
      if (Directory.Exists(staging)) Directory.Delete(staging, true);
      ZipFile.ExtractToDirectory(archive, staging);
      string exeCheck = Path.Combine(staging, "bin", "StremioCinema.exe");
      string cygCheck = Path.Combine(staging, "bin", "cygwin1.dll");
      if (!File.Exists(exeCheck) || !File.Exists(cygCheck))
        throw new Exception("Incomplete embedded Windows runtime.");
      if (Directory.Exists(app)) Directory.Delete(app, true);
      Directory.Move(staging, app);
      File.WriteAllText(versionFile, hash);
    }
    try { File.Delete(archive); } catch { }
    foreach (string dir in new string[] {"tmp", @"var\log", "home"}) Directory.CreateDirectory(Path.Combine(app, dir));
    string bin = Path.Combine(app, "bin");
    string exe = Path.Combine(bin, "StremioCinema.exe");
    string xwin = Path.Combine(bin, "XWin.exe");
    string cygpath = Path.Combine(bin, "cygpath.exe");
    foreach (string file in new string[] {exe, xwin, cygpath}) {
      if (!File.Exists(file)) throw new Exception("Missing embedded file: " + file);
    }
    string pathEnv = bin + ";" + Environment.GetEnvironmentVariable("PATH");
    string dataDir = Path.Combine(Root, "data");
    Directory.CreateDirectory(dataDir);
    string home = CygPath(cygpath, dataDir, pathEnv);
    string xkb = CygPath(cygpath, Path.Combine(app, @"usr\share\X11\xkb"), pathEnv);
    string fonts = CygPath(cygpath, Path.Combine(app, @"etc\fonts"), pathEnv);

    ProcessStartInfo serverStart = ProcessInfo(xwin, app, bin, home, xkb, fonts);
    serverStart.Arguments = ":17 -multiwindow -clipboard -nolisten tcp";
    using (Process server = Process.Start(serverStart)) {
      if (server == null) throw new Exception("The embedded display server couldn't start.");
      try {
        Thread.Sleep(2800);
        if (server.HasExited) throw new Exception("Embedded XWin exited: " + server.ExitCode);
        ProcessStartInfo cinemaStart = ProcessInfo(exe, app, bin, home, xkb, fonts);
        using (Process cinema = Process.Start(cinemaStart)) {
          if (cinema == null) throw new Exception("Stremio Cinema couldn't start.");
          cinema.WaitForExit();
          if (cinema.ExitCode != 0)
            throw new Exception("Stremio Cinema exited with error " + cinema.ExitCode + ".");
        }
      } finally {
        if (!server.HasExited) {
          try { server.Kill(); server.WaitForExit(3000); } catch { }
        }
      }
    }
  }
}
