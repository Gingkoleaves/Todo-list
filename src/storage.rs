use chrono::{DateTime, Local};
use serde::{Deserialize, Serialize};
use std::{
    fs,
    path::{Path, PathBuf},
};

#[derive(Clone, Serialize, Deserialize, Debug)]
pub struct Item {
    pub id: String,
    pub group: String,
    pub title: String,
    #[serde(default)]
    pub description: String,
    #[serde(default)]
    pub done: bool,
    #[serde(default)]
    pub created: String,
    #[serde(default, rename = "archivedAt")]
    pub archived_at: Option<String>,
}
#[derive(Clone, Serialize, Deserialize)]
#[serde(default)]
pub struct Data {
    pub version: u32,
    pub groups: Vec<String>,
    pub items: Vec<Item>,
    pub locked: bool,
    pub size: [f32; 2],
    pub position: Option<[f32; 2]>,
}
impl Default for Data {
    fn default() -> Self {
        Self {
            version: 1,
            groups: vec!["日常".into()],
            items: vec![],
            locked: false,
            size: [400., 520.],
            position: None,
        }
    }
}
impl Data {
    pub fn normalize(&mut self) {
        self.groups
            .retain(|s| !s.trim().is_empty() && s != "Object[] Array" && s != "System.Object[]");
        for i in &self.items {
            if !self.groups.contains(&i.group) {
                self.groups.push(i.group.clone());
            }
        }
        if !self.groups.iter().any(|s| s == "日常") {
            self.groups.insert(0, "日常".into());
        }
        let mut seen = std::collections::HashSet::new();
        self.groups.retain(|s| seen.insert(s.clone()));
    }
    pub fn archive(&mut self, id: &str, done: bool) {
        if let Some(i) = self.items.iter_mut().find(|i| i.id == id) {
            i.done = done;
            i.archived_at = done.then(|| Local::now().to_rfc3339());
        }
    }
    pub fn delete_group(&mut self, name: &str) -> bool {
        if name == "日常" || self.items.iter().any(|i| i.group == name) {
            return false;
        }
        self.groups.retain(|g| g != name);
        true
    }
    pub fn move_item(&mut self, id: &str, group: &str) {
        if self.groups.iter().any(|g| g == group) {
            if let Some(i) = self.items.iter_mut().find(|i| i.id == id) {
                i.group = group.into();
            }
        }
    }
}
pub fn duration(item: &Item) -> String {
    let pair = DateTime::parse_from_rfc3339(&item.created).ok().zip(
        item.archived_at
            .as_ref()
            .and_then(|s| DateTime::parse_from_rfc3339(s).ok()),
    );
    pair.map(|(a, b)| format!("{} 天", (b.date_naive() - a.date_naive()).num_days().max(0)))
        .unwrap_or("时长未知".into())
}
#[cfg(target_os = "windows")]
pub fn data_dir() -> PathBuf {
    std::env::var_os("LOCALAPPDATA")
        .map(PathBuf::from)
        .unwrap_or_else(|| PathBuf::from("."))
        .join("Liubai")
}
#[cfg(target_os = "windows")]
#[repr(C)]
struct Blob {
    len: u32,
    ptr: *mut u8,
}
#[cfg(target_os = "windows")]
#[link(name = "crypt32")]
unsafe extern "system" {
    fn CryptProtectData(
        input: *const Blob,
        desc: *const u16,
        entropy: *const Blob,
        res: *mut std::ffi::c_void,
        prompt: *mut std::ffi::c_void,
        flags: u32,
        output: *mut Blob,
    ) -> i32;
    fn CryptUnprotectData(
        input: *const Blob,
        desc: *mut *mut u16,
        entropy: *const Blob,
        res: *mut std::ffi::c_void,
        prompt: *mut std::ffi::c_void,
        flags: u32,
        output: *mut Blob,
    ) -> i32;
}
#[cfg(target_os = "windows")]
#[link(name = "kernel32")]
unsafe extern "system" {
    fn LocalFree(ptr: *mut std::ffi::c_void) -> *mut std::ffi::c_void;
    fn MoveFileExW(from: *const u16, to: *const u16, flags: u32) -> i32;
}
#[cfg(target_os = "windows")]
fn crypt(bytes: &[u8], encrypt: bool) -> Result<Vec<u8>, String> {
    let input = Blob {
        len: bytes.len() as u32,
        ptr: bytes.as_ptr() as *mut u8,
    };
    let mut output = Blob {
        len: 0,
        ptr: std::ptr::null_mut(),
    };
    unsafe {
        let ok = if encrypt {
            CryptProtectData(
                &input,
                std::ptr::null(),
                std::ptr::null(),
                std::ptr::null_mut(),
                std::ptr::null_mut(),
                1,
                &mut output,
            )
        } else {
            CryptUnprotectData(
                &input,
                std::ptr::null_mut(),
                std::ptr::null(),
                std::ptr::null_mut(),
                std::ptr::null_mut(),
                1,
                &mut output,
            )
        };
        if ok == 0 {
            return Err(format!(
                "Windows 数据保护失败：{}",
                std::io::Error::last_os_error()
            ));
        }
        let result = std::slice::from_raw_parts(output.ptr, output.len as usize).to_vec();
        LocalFree(output.ptr.cast());
        Ok(result)
    }
}
pub fn save(path: &Path, data: &Data) -> Result<(), String> {
    let raw = serde_json::to_vec(data).map_err(|e| e.to_string())?;
    let encrypted = crypt(&raw, true)?;
    let mut text = String::from(if cfg!(windows) {
        "LIUBAI-DPAPI-1\n"
    } else {
        "LIUBAI-AES-1\n"
    });
    for b in encrypted {
        use std::fmt::Write;
        write!(text, "{b:02x}").unwrap();
    }
    fs::create_dir_all(path.parent().unwrap()).map_err(|e| e.to_string())?;
    let tmp = path.with_extension("tmp");
    fs::write(&tmp, text).map_err(|e| e.to_string())?;
    if path.exists() {
        fs::copy(path, path.with_extension("bak")).map_err(|e| e.to_string())?;
    }
    #[cfg(target_os = "windows")]
    {
        use std::os::windows::ffi::OsStrExt;
        let a: Vec<_> = tmp.as_os_str().encode_wide().chain(Some(0)).collect();
        let b: Vec<_> = path.as_os_str().encode_wide().chain(Some(0)).collect();
        if unsafe { MoveFileExW(a.as_ptr(), b.as_ptr(), 1 | 8) } == 0 {
            return Err(std::io::Error::last_os_error().to_string());
        }
    }
    #[cfg(target_os = "linux")]
    {
        std::fs::rename(&tmp, path).map_err(|e| e.to_string())?;
    }
    Ok(())
}
pub fn load(path: &Path) -> Result<Data, String> {
    if !path.exists() {
        return Ok(Data::default());
    }
    let text = fs::read_to_string(path).map_err(|e| e.to_string())?;
    let hex = text
        .strip_prefix(if cfg!(windows) {
            "LIUBAI-DPAPI-1\n"
        } else {
            "LIUBAI-AES-1\n"
        })
        .ok_or("数据文件格式不正确")?;
    if hex.len() % 2 != 0 || !hex.is_ascii() {
        return Err("加密数据损坏".into());
    }
    let bytes = (0..hex.len())
        .step_by(2)
        .map(|i| u8::from_str_radix(&hex[i..i + 2], 16).map_err(|e| e.to_string()))
        .collect::<Result<Vec<_>, _>>()?;
    let plain = crypt(&bytes, false)?;
    let mut d: Data = serde_json::from_slice(&plain).map_err(|e| e.to_string())?;
    d.normalize();
    Ok(d)
}
fn flatten(v: serde_json::Value) -> Vec<serde_json::Value> {
    match v {
        serde_json::Value::Array(a) => a.into_iter().flat_map(flatten).collect(),
        serde_json::Value::Object(ref o) if o.contains_key("value") && o.contains_key("Count") => {
            flatten(o["value"].clone())
        }
        v => vec![v],
    }
}
pub fn import(dir: &Path, data: &mut Data) -> Result<usize, String> {
    let text = fs::read_to_string(dir.join("entries.json")).map_err(|e| e.to_string())?;
    let values = flatten(
        serde_json::from_str(text.trim_start_matches('\u{feff}')).map_err(|e| e.to_string())?,
    );
    let mut items = vec![];
    for v in values {
        items.push(serde_json::from_value::<Item>(v).map_err(|e| e.to_string())?);
    }
    let mut groups = vec![];
    let path = dir.join("groups.json");
    if path.exists() {
        let text = fs::read_to_string(path).map_err(|e| e.to_string())?;
        for v in flatten(
            serde_json::from_str(text.trim_start_matches('\u{feff}')).map_err(|e| e.to_string())?,
        ) {
            if let Some(s) = v.as_str() {
                groups.push(s.to_owned())
            }
        }
    }
    let mut n = 0;
    for i in items {
        if !data.items.iter().any(|x| x.id == i.id) {
            data.items.push(i);
            n += 1
        }
    }
    data.groups.extend(groups);
    data.normalize();
    Ok(n)
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn encrypted_roundtrip() {
        let p = std::env::temp_dir().join(format!("liubai-test-{}.enc", uuid::Uuid::new_v4()));
        let d = Data::default();
        save(&p, &d).unwrap();
        assert!(!fs::read_to_string(&p).unwrap().contains("日常"));
        assert_eq!(load(&p).unwrap().groups, d.groups);
        fs::remove_file(p).unwrap();
    }
    #[test]
    fn archive_and_groups() {
        let mut d = Data::default();
        d.groups.push("研究".into());
        d.items.push(Item {
            id: "1".into(),
            group: "研究".into(),
            title: "事项".into(),
            description: String::new(),
            done: false,
            created: "2026-12-01T10:00:00+08:00".into(),
            archived_at: None,
        });
        assert!(!d.delete_group("研究"));
        assert!(!d.delete_group("日常"));
        d.archive("1", true);
        assert!(d.items[0].archived_at.is_some());
        d.items[0].archived_at = Some("2026-12-03T12:00:00+08:00".into());
        assert_eq!(duration(&d.items[0]), "2 天");
        d.archive("1", false);
        assert!(d.items[0].archived_at.is_none());
        d.move_item("1", "日常");
        assert!(d.delete_group("研究"));
    }
    #[test]
    fn import_wrapped() {
        let dir = std::env::temp_dir().join(uuid::Uuid::new_v4().to_string());
        fs::create_dir(&dir).unwrap();
        fs::write(dir.join("entries.json"),r#"[{"value":[{"id":"x","group":"COAST","title":"test","created":"2026-12-03T10:00:00+08:00"}],"Count":1}]"#).unwrap();
        let mut d = Data::default();
        assert_eq!(import(&dir, &mut d).unwrap(), 1);
        assert_eq!(import(&dir, &mut d).unwrap(), 0);
        fs::remove_dir_all(dir).unwrap();
    }
}

#[cfg(target_os = "linux")]
pub fn data_dir() -> PathBuf {
    std::env::var_os("XDG_DATA_HOME")
        .map(PathBuf::from)
        .unwrap_or_else(|| {
            PathBuf::from(std::env::var_os("HOME").unwrap_or_default()).join(".local/share")
        })
        .join("liubai")
}
#[cfg(target_os = "linux")]
fn crypt(bytes: &[u8], encrypt: bool) -> Result<Vec<u8>, String> {
    use aes_gcm::{
        Aes256Gcm, KeyInit, Nonce,
        aead::{Aead, OsRng, rand_core::RngCore},
    };
    use std::io::Write;
    use std::os::unix::fs::{OpenOptionsExt, PermissionsExt};
    let dir = data_dir();
    fs::create_dir_all(&dir).map_err(|e| e.to_string())?;
    fs::set_permissions(&dir, fs::Permissions::from_mode(0o700)).map_err(|e| e.to_string())?;
    let keypath = dir.join("key.bin");
    let key = if keypath.exists() {
        fs::read(&keypath).map_err(|e| e.to_string())?
    } else {
        if !encrypt {
            return Err("加密密钥不存在".into());
        }
        let mut key = vec![0u8; 32];
        OsRng.fill_bytes(&mut key);
        let mut file = fs::OpenOptions::new()
            .write(true)
            .create_new(true)
            .mode(0o600)
            .open(&keypath)
            .map_err(|e| e.to_string())?;
        file.write_all(&key).map_err(|e| e.to_string())?;
        key
    };
    let cipher = Aes256Gcm::new_from_slice(&key).map_err(|e| e.to_string())?;
    if encrypt {
        let mut nonce = [0u8; 12];
        OsRng.fill_bytes(&mut nonce);
        let enc = cipher
            .encrypt(Nonce::from_slice(&nonce), bytes)
            .map_err(|_| "加密失败")?;
        let mut out = nonce.to_vec();
        out.extend(enc);
        Ok(out)
    } else {
        if bytes.len() < 12 {
            return Err("加密文件损坏".into());
        }
        cipher
            .decrypt(Nonce::from_slice(&bytes[..12]), &bytes[12..])
            .map_err(|_| "文件解密失败".into())
    }
}
