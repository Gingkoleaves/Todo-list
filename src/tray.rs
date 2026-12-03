use eframe::egui::Context;
use std::sync::mpsc::{self, Receiver, Sender};
use tray_icon::{
    Icon, TrayIcon, TrayIconBuilder, TrayIconEvent,
    menu::{Menu, MenuEvent, MenuItem},
};

#[derive(Clone, Copy, Debug)]
pub enum Action {
    Show,
    Hide,
    Toggle,
    Quit,
}

pub struct Tray {
    pub events: Receiver<Action>,
    #[cfg(windows)]
    _icon: TrayIcon,
}

fn create(ctx: Context, tx: Sender<Action>) -> Result<TrayIcon, String> {
    let menu = Menu::new();
    let show = MenuItem::with_id("show", "显示留白", true, None);
    let hide = MenuItem::with_id("hide", "隐藏留白", true, None);
    let quit = MenuItem::with_id("quit", "退出留白", true, None);
    menu.append_items(&[&show, &hide, &quit])
        .map_err(|e| e.to_string())?;
    let menu_ctx = ctx.clone();
    let menu_tx = tx.clone();
    MenuEvent::set_event_handler(Some(move |event: MenuEvent| {
        let action = match event.id.as_ref() {
            "show" => Action::Show,
            "hide" => Action::Hide,
            "quit" => Action::Quit,
            _ => return,
        };
        let _ = menu_tx.send(action);
        menu_ctx.request_repaint();
    }));
    TrayIconEvent::set_event_handler(Some(move |event| {
        if matches!(
            event,
            TrayIconEvent::Click {
                button: tray_icon::MouseButton::Left,
                button_state: tray_icon::MouseButtonState::Up,
                ..
            }
        ) {
            let _ = tx.send(Action::Toggle);
            ctx.request_repaint();
        }
    }));
    let image = crate::app_icon();
    let icon = Icon::from_rgba(image.rgba, image.width, image.height).map_err(|e| e.to_string())?;
    TrayIconBuilder::new()
        .with_tooltip("留白 · 显示 / 隐藏")
        .with_icon(icon)
        .with_menu(Box::new(menu))
        .with_menu_on_left_click(false)
        .build()
        .map_err(|e| e.to_string())
}

impl Tray {
    pub fn new(ctx: Context) -> Result<Self, String> {
        let (tx, events) = mpsc::channel();
        #[cfg(windows)]
        {
            Ok(Self {
                events,
                _icon: create(ctx, tx)?,
            })
        }
        #[cfg(target_os = "linux")]
        {
            // AppIndicator requires a GTK loop; eframe owns a separate winit loop.
            let (ready_tx, ready_rx) = mpsc::sync_channel(1);
            std::thread::spawn(move || {
                let result = gtk::init()
                    .map_err(|e| e.to_string())
                    .and_then(|_| create(ctx, tx));
                match result {
                    Ok(_icon) => {
                        let _ = ready_tx.send(Ok(()));
                        gtk::main();
                    }
                    Err(error) => {
                        let _ = ready_tx.send(Err(error));
                    }
                }
            });
            ready_rx.recv().map_err(|e| e.to_string())??;
            Ok(Self { events })
        }
    }
}

#[cfg(target_os = "linux")]
impl Drop for Tray {
    fn drop(&mut self) {
        gtk::glib::idle_add_once(gtk::main_quit);
    }
}
