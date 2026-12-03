#[cfg(any(target_os = "linux", test))]
use std::path::Path;

#[cfg(windows)]
mod platform {
    use std::{ffi::c_void, ptr};
    const RUN: &str = r"Software\Microsoft\Windows\CurrentVersion\Run";
    const NAME: &str = "Liubai";
    type Key = *mut c_void;
    fn wide(s: &str) -> Vec<u16> {
        s.encode_utf16().chain(Some(0)).collect()
    }
    fn hkcu() -> Key {
        (-2147483647isize) as Key
    }
    #[link(name = "advapi32")]
    unsafe extern "system" {
        fn RegOpenKeyExW(
            key: Key,
            path: *const u16,
            options: u32,
            access: u32,
            out: *mut Key,
        ) -> i32;
        fn RegCreateKeyExW(
            key: Key,
            path: *const u16,
            res: u32,
            class: *mut u16,
            options: u32,
            access: u32,
            security: *const c_void,
            out: *mut Key,
            disposition: *mut u32,
        ) -> i32;
        fn RegQueryValueExW(
            key: Key,
            name: *const u16,
            res: *mut u32,
            kind: *mut u32,
            data: *mut u8,
            size: *mut u32,
        ) -> i32;
        fn RegSetValueExW(
            key: Key,
            name: *const u16,
            res: u32,
            kind: u32,
            data: *const u8,
            size: u32,
        ) -> i32;
        fn RegDeleteValueW(key: Key, name: *const u16) -> i32;
        fn RegCloseKey(key: Key) -> i32;
        #[cfg(test)]
        fn RegDeleteKeyW(key: Key, path: *const u16) -> i32;
    }
    struct Handle(Key);
    impl Drop for Handle {
        fn drop(&mut self) {
            unsafe {
                RegCloseKey(self.0);
            }
        }
    }
    fn read_at(path: &str) -> Result<bool, String> {
        let mut key = ptr::null_mut();
        let code = unsafe { RegOpenKeyExW(hkcu(), wide(path).as_ptr(), 0, 1, &mut key) };
        if code == 2 {
            return Ok(false);
        }
        if code != 0 {
            return Err(format!("读取自启设置失败（{code}）"));
        }
        let key = Handle(key);
        let mut bytes = 0;
        let mut kind = 0;
        let code = unsafe {
            RegQueryValueExW(
                key.0,
                wide(NAME).as_ptr(),
                ptr::null_mut(),
                &mut kind,
                ptr::null_mut(),
                &mut bytes,
            )
        };
        if code == 2 {
            return Ok(false);
        }
        if code != 0 {
            return Err(format!("读取自启设置失败（{code}）"));
        }
        Ok(kind == 1 && bytes > 2)
    }
    fn write_at(path: &str, command: Option<&str>) -> Result<(), String> {
        let mut key = ptr::null_mut();
        let code = unsafe {
            RegCreateKeyExW(
                hkcu(),
                wide(path).as_ptr(),
                0,
                ptr::null_mut(),
                0,
                3,
                ptr::null(),
                &mut key,
                ptr::null_mut(),
            )
        };
        if code != 0 {
            return Err(format!("保存自启设置失败（{code}）"));
        }
        let key = Handle(key);
        let code = if let Some(command) = command {
            let value = wide(command);
            unsafe {
                RegSetValueExW(
                    key.0,
                    wide(NAME).as_ptr(),
                    0,
                    1,
                    value.as_ptr().cast(),
                    (value.len() * 2) as u32,
                )
            }
        } else {
            unsafe { RegDeleteValueW(key.0, wide(NAME).as_ptr()) }
        };
        if code != 0 && !(command.is_none() && code == 2) {
            return Err(format!("保存自启设置失败（{code}）"));
        }
        Ok(())
    }
    pub fn enabled() -> Result<bool, String> {
        read_at(RUN)
    }
    pub fn set(enabled: bool) -> Result<(), String> {
        let exe = std::env::current_exe().map_err(|e| e.to_string())?;
        write_at(
            RUN,
            enabled.then(|| format!("\"{}\"", exe.display())).as_deref(),
        )
    }
    #[cfg(test)]
    mod tests {
        use super::*;
        #[test]
        fn isolated_registry_roundtrip() {
            // Deliberately outside the Run key: this test never enables real autostart.
            let path = format!(r"Software\Liubai\Tests\{}", uuid::Uuid::new_v4());
            assert!(!read_at(&path).unwrap());
            write_at(&path, Some(r#""C:\Example App\liubai.exe""#)).unwrap();
            assert!(read_at(&path).unwrap());
            write_at(&path, None).unwrap();
            assert!(!read_at(&path).unwrap());
            unsafe {
                RegDeleteKeyW(hkcu(), wide(&path).as_ptr());
            }
        }
    }
}
#[cfg(target_os = "linux")]
mod platform {
    use super::*;
    use std::{fs, path::PathBuf};
    fn entry() -> PathBuf {
        std::env::var_os("XDG_CONFIG_HOME")
            .map(PathBuf::from)
            .unwrap_or_else(|| {
                PathBuf::from(std::env::var_os("HOME").unwrap_or_default()).join(".config")
            })
            .join("autostart/liubai.desktop")
    }
    pub fn enabled() -> Result<bool, String> {
        match fs::read_to_string(entry()) {
            Ok(s) => Ok(!s.lines().any(|l| l.trim() == "Hidden=true")),
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => Ok(false),
            Err(e) => Err(e.to_string()),
        }
    }
    pub fn set(enabled: bool) -> Result<(), String> {
        let path = entry();
        if !enabled {
            return match fs::remove_file(path) {
                Ok(()) => Ok(()),
                Err(e) if e.kind() == std::io::ErrorKind::NotFound => Ok(()),
                Err(e) => Err(e.to_string()),
            };
        }
        let exe = std::env::current_exe().map_err(|e| e.to_string())?;
        let text = desktop_entry(&exe)?;
        fs::create_dir_all(path.parent().unwrap()).map_err(|e| e.to_string())?;
        let tmp = path.with_extension("tmp");
        fs::write(&tmp, text).map_err(|e| e.to_string())?;
        fs::rename(tmp, path).map_err(|e| e.to_string())
    }
}
#[cfg(any(target_os = "linux", test))]
fn desktop_entry(exe: &Path) -> Result<String, String> {
    let raw = exe.to_str().ok_or("应用路径不是 UTF-8")?;
    if raw.contains(['\n', '\r']) {
        return Err("应用路径包含换行符".into());
    }
    let quoted = raw
        .replace('\\', "\\\\")
        .replace('"', "\\\"")
        .replace('`', "\\`")
        .replace('$', "\\$")
        .replace('%', "%%");
    // Desktop Entry string escaping is applied after Exec argument escaping.
    let quoted = quoted.replace('\\', "\\\\");
    Ok(format!(
        "[Desktop Entry]\nType=Application\nName=Liubai\nExec=\"{quoted}\"\nTerminal=false\nX-GNOME-Autostart-enabled=true\n"
    ))
}
pub use platform::{enabled, set};
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn desktop_entry_quotes_path() {
        let s = desktop_entry(Path::new("/home/user/My Apps/liubai")).unwrap();
        assert!(s.contains("Exec=\"/home/user/My Apps/liubai\""));
        assert!(s.contains("Terminal=false"));
        assert!(desktop_entry(Path::new("bad\npath")).is_err());
    }
}
