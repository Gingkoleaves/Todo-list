#![cfg_attr(target_os = "windows", windows_subsystem = "windows")]
mod autostart;
mod storage;
mod tray;
use chrono::Local;
use eframe::egui::{self, *};
use std::{
    collections::HashSet,
    path::PathBuf,
    time::{Duration, Instant},
};
use storage::{Data, Item};

const COLORS: [Color32; 6] = [
    Color32::from_rgb(255, 186, 144),
    Color32::from_rgb(214, 177, 255),
    Color32::from_rgb(168, 199, 250),
    Color32::from_rgb(255, 174, 212),
    Color32::from_rgb(139, 228, 207),
    Color32::from_rgb(255, 224, 140),
];
struct Diary {
    data: Data,
    path: PathBuf,
    selected: String,
    closed: HashSet<String>,
    archives: HashSet<String>,
    editing: Option<String>,
    new_group: String,
    new_item: String,
    folded: bool,
    dragging: Option<String>,
    drop_group: Option<String>,
    error: Option<String>,
    readonly: bool,
    dirty: Option<Instant>,
    import_open: bool,
    import_path: String,
    notice: String,
    smoke: bool,
    frames: u32,
    autostart: bool,
    tray: Option<tray::Tray>,
    hidden: bool,
    quitting: bool,
}
fn input_hover(ui: &mut Ui, id: &str) {
    let rect = Rect::from_min_size(ui.cursor().min, vec2(ui.available_width(), 28.));
    let active = ui
        .input(|i| i.pointer.hover_pos())
        .is_some_and(|p| rect.contains(p))
        || ui.memory(|m| m.has_focus(Id::new(id)));
    let t = ui
        .ctx()
        .animate_bool_with_time(Id::new((id, "highlight")), active, 0.14);
    ui.painter().rect_filled(
        rect,
        7,
        Color32::from_rgba_unmultiplied(139, 228, 207, (12. + 25. * t) as u8),
    );
}
fn save_button(ui: &mut Ui) -> Response {
    let (rect, response) = ui.allocate_exact_size(vec2(24., 28.), Sense::click());
    if response.hovered() {
        ui.painter()
            .rect_filled(rect, 4, Color32::from_white_alpha(45));
    }
    let c = rect.center();
    ui.painter().line_segment(
        [c + vec2(-5., 0.), c + vec2(-1., 4.)],
        Stroke::new(1.8, COLORS[4]),
    );
    ui.painter().line_segment(
        [c + vec2(-1., 4.), c + vec2(6., -5.)],
        Stroke::new(1.8, COLORS[4]),
    );
    response
}
fn toggle(set: &mut HashSet<String>, s: &str) {
    if !set.remove(s) {
        set.insert(s.into());
    }
}
fn button(
    ui: &mut Ui,
    rect: Rect,
    id: impl std::hash::Hash + std::fmt::Debug,
    text: &str,
    color: Color32,
    size: f32,
) -> Response {
    let r = ui.interact(rect, Id::new(id), Sense::click());
    ui.painter().text(
        rect.center(),
        Align2::CENTER_CENTER,
        text,
        FontId::proportional(size),
        color,
    );
    r
}
impl Diary {
    fn new(cc: &eframe::CreationContext<'_>, path: PathBuf, smoke: bool) -> Self {
        #[cfg(windows)]
        enable_native_transparency(cc);
        let mut fonts = FontDefinitions::default();
        let candidates = if cfg!(windows) {
            vec!["C:/Windows/Fonts/msyh.ttc"]
        } else {
            vec![
                "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",
                "/usr/share/fonts/truetype/wqy/wqy-microhei.ttc",
            ]
        };
        for p in candidates {
            if let Ok(bytes) = std::fs::read(p) {
                fonts
                    .font_data
                    .insert("cjk".into(), FontData::from_owned(bytes).into());
                fonts
                    .families
                    .get_mut(&FontFamily::Proportional)
                    .unwrap()
                    .insert(0, "cjk".into());
                break;
            }
        }
        let mut bold_family = fonts.families[&FontFamily::Proportional].clone();
        for path in [
            "C:/Windows/Fonts/msyhbd.ttc",
            "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc",
        ] {
            if let Ok(bytes) = std::fs::read(path) {
                fonts
                    .font_data
                    .insert("cjk-bold".into(), FontData::from_owned(bytes).into());
                bold_family.insert(0, "cjk-bold".into());
                break;
            }
        }
        fonts
            .families
            .insert(FontFamily::Name("bold".into()), bold_family);
        cc.egui_ctx.set_fonts(fonts);
        let mut style = (*cc.egui_ctx.style_of(Theme::Dark)).clone();
        style.visuals = Visuals::dark();
        style.visuals.panel_fill = Color32::TRANSPARENT;
        style.visuals.window_fill = Color32::from_rgb(34, 42, 53);
        style.spacing.item_spacing = vec2(4., 5.);
        style
            .text_styles
            .insert(TextStyle::Body, FontId::proportional(15.));
        cc.egui_ctx.set_theme(Theme::Dark);
        cc.egui_ctx.set_style_of(Theme::Dark, style);
        let (data, error, readonly) = match storage::load(&path) {
            Ok(d) => (d, None, false),
            Err(e) => (
                Data::default(),
                Some(format!("无法读取数据，已停止保存以保护原文件：{e}")),
                true,
            ),
        };
        if let Some(p) = data.position {
            cc.egui_ctx
                .send_viewport_cmd(ViewportCommand::OuterPosition(pos2(p[0], p[1])));
        }
        cc.egui_ctx
            .send_viewport_cmd(ViewportCommand::InnerSize(vec2(data.size[0], data.size[1])));
        let startup = if smoke {
            Ok(false)
        } else {
            autostart::enabled()
        };
        let startup_error = startup.as_ref().err().cloned();
        let (tray, tray_error) = if smoke {
            (None, None)
        } else {
            match tray::Tray::new(cc.egui_ctx.clone()) {
                Ok(tray) => (Some(tray), None),
                Err(e) => (None, Some(format!("无法创建系统托盘：{e}"))),
            }
        };
        Self {
            tray,
            hidden: false,
            quitting: false,
            autostart: startup.unwrap_or(false),
            data,
            path,
            selected: "日常".into(),
            closed: HashSet::new(),
            archives: HashSet::new(),
            editing: None,
            new_group: String::new(),
            new_item: String::new(),
            folded: false,
            dragging: None,
            drop_group: None,
            error: error.or(startup_error).or(tray_error),
            readonly,
            dirty: None,
            import_open: false,
            import_path: String::new(),
            notice: String::new(),
            smoke,
            frames: 0,
        }
    }
    fn hide(&mut self, ctx: &Context) {
        if self.tray.is_none() {
            self.error = Some("系统托盘不可用，无法隐藏窗口。可在时间行右键菜单退出。".into());
            return;
        }
        self.flush();
        self.hidden = true;
        ctx.send_viewport_cmd(ViewportCommand::Visible(false));
    }
    fn show(&mut self, ctx: &Context) {
        self.hidden = false;
        ctx.send_viewport_cmd(ViewportCommand::Visible(true));
        ctx.send_viewport_cmd(ViewportCommand::Minimized(false));
        ctx.send_viewport_cmd(ViewportCommand::Focus);
    }
    fn quit(&mut self, ctx: &Context) {
        self.flush();
        self.quitting = true;
        ctx.send_viewport_cmd(ViewportCommand::Close);
        ctx.request_repaint();
    }
    fn changed(&mut self) {
        self.dirty = Some(Instant::now());
    }
    fn flush(&mut self) {
        if self.dirty.is_some() && !self.readonly && !self.smoke {
            match storage::save(&self.path, &self.data) {
                Ok(()) => self.dirty = None,
                Err(e) => {
                    self.error = Some(e);
                    self.dirty = None
                }
            }
        }
    }
    fn fold(&mut self, ctx: &Context) {
        self.folded = !self.folded;
        ctx.send_viewport_cmd(ViewportCommand::MinInnerSize(vec2(
            360.,
            if self.folded { 54. } else { 280. },
        )));
        ctx.send_viewport_cmd(ViewportCommand::InnerSize(if self.folded {
            vec2(self.data.size[0], 54.)
        } else {
            vec2(self.data.size[0], self.data.size[1])
        }));
    }
    fn header(&mut self, ui: &mut Ui) {
        let (rect, _) = ui.allocate_exact_size(vec2(ui.available_width(), 38.), Sense::hover());
        ui.painter()
            .rect_filled(rect, 8, Color32::from_rgba_unmultiplied(55, 75, 88, 170));
        let close = Rect::from_min_size(pos2(rect.right() - 28., rect.top()), vec2(28., 38.));
        let lock = Rect::from_min_size(pos2(close.left() - 56., rect.top()), vec2(56., 38.));
        if button(ui, close, "close", "×", Color32::WHITE, 17.).clicked() {
            self.hide(ui.ctx())
        }
        if button(
            ui,
            lock,
            "lock",
            if self.data.locked {
                "已锁定"
            } else {
                "锁定"
            },
            if self.data.locked {
                COLORS[4]
            } else {
                Color32::WHITE
            },
            12.,
        )
        .clicked()
        {
            self.data.locked = !self.data.locked;
            self.changed();
        }
        let switch =
            Rect::from_center_size(pos2(lock.left() - 39., rect.center().y), vec2(70., 26.));
        let sr = ui.interact(switch, Id::new("autostart-switch"), Sense::click());
        if sr.clicked() && !self.smoke {
            match autostart::set(!self.autostart) {
                Ok(()) => self.autostart = !self.autostart,
                Err(e) => self.error = Some(e),
            }
        }
        let progress =
            ui.ctx()
                .animate_bool_with_time(Id::new("autostart-animation"), self.autostart, 0.18);
        let background = if self.autostart {
            Color32::from_rgba_unmultiplied(85, 160, 143, 125)
        } else {
            Color32::from_white_alpha(if sr.hovered() { 40 } else { 22 })
        };
        ui.painter().rect_filled(switch, 13, background);
        ui.painter().text(
            pos2(switch.left() + 7., switch.center().y),
            Align2::LEFT_CENTER,
            "自启",
            FontId::proportional(11.),
            if self.autostart {
                COLORS[4]
            } else {
                Color32::from_gray(210)
            },
        );
        let track = Rect::from_center_size(
            pos2(switch.right() - 20., switch.center().y),
            vec2(28., 16.),
        );
        ui.painter()
            .rect_filled(track, 8, Color32::from_black_alpha(65));
        ui.painter().circle_filled(
            pos2(track.left() + 8. + progress * 12., track.center().y),
            6.,
            if self.autostart {
                COLORS[4]
            } else {
                Color32::from_gray(190)
            },
        );
        let title = Rect::from_min_max(rect.min, pos2(switch.left() - 3., rect.bottom()));
        let r = ui.interact(title, Id::new("time"), Sense::click_and_drag());
        ui.painter().text(
            pos2(title.left() + 10., title.center().y),
            Align2::LEFT_CENTER,
            Local::now().format("%Y-%m-%d  %H:%M").to_string(),
            FontId::new(
                (title.width() / 210. * 20.).clamp(14., 20.),
                FontFamily::Name("bold".into()),
            ),
            Color32::WHITE,
        );
        if r.clicked() {
            self.fold(ui.ctx())
        }
        if r.drag_started() && !self.data.locked {
            ui.ctx().send_viewport_cmd(ViewportCommand::StartDrag)
        }
        r.context_menu(|ui| {
            if ui.button("导入旧版日记…").clicked() {
                self.import_open = true;
                ui.close();
            }
            if ui.button("退出留白").clicked() {
                self.quit(ui.ctx())
            }
        });
    }
    fn footer(&mut self, ui: &mut Ui) {
        input_hover(ui, "new-group");
        ui.horizontal(|ui| {
            let r = ui.add_sized(
                [ui.available_width() - 30., 28.],
                TextEdit::singleline(&mut self.new_group)
                    .id(Id::new("new-group"))
                    .frame(egui::Frame::NONE)
                    .margin(Margin::symmetric(10, 3))
                    .vertical_align(Align::Center)
                    .font(FontId::proportional(15.))
                    .text_color(Color32::from_rgb(225, 250, 242))
                    .hint_text(RichText::new("新建组").color(Color32::from_rgb(184, 232, 217))),
            );
            let enter = r.lost_focus() && ui.input(|i| i.key_pressed(Key::Enter));
            if save_button(ui).clicked() || enter {
                let g = self.new_group.trim().to_string();
                if !g.is_empty() {
                    if !self.data.groups.contains(&g) {
                        self.data.groups.push(g.clone());
                    }
                    self.selected = g.clone();
                    self.closed.remove(&g);
                    self.new_group.clear();
                    self.changed();
                }
            }
        });
        input_hover(ui, "new-item");
        ui.horizontal(|ui| {
            let r = ui.add_sized(
                [ui.available_width() - 30., 28.],
                TextEdit::singleline(&mut self.new_item)
                    .id(Id::new("new-item"))
                    .frame(egui::Frame::NONE)
                    .margin(Margin::symmetric(10, 3))
                    .vertical_align(Align::Center)
                    .font(FontId::proportional(15.))
                    .text_color(Color32::from_rgb(225, 250, 242))
                    .hint_text(RichText::new("新建事项").color(Color32::from_rgb(184, 232, 217))),
            );
            let enter = r.lost_focus() && ui.input(|i| i.key_pressed(Key::Enter));
            if save_button(ui).clicked() || enter {
                let title = self.new_item.trim().to_string();
                if !title.is_empty() && self.data.groups.contains(&self.selected) {
                    self.data.items.push(Item {
                        id: uuid::Uuid::new_v4().to_string(),
                        group: self.selected.clone(),
                        title,
                        description: String::new(),
                        done: false,
                        created: Local::now().to_rfc3339(),
                        archived_at: None,
                    });
                    self.closed.remove(&self.selected);
                    self.new_item.clear();
                    self.changed();
                    r.request_focus();
                }
            }
        });
        let (rect, r) = ui.allocate_exact_size(vec2(ui.available_width(), 14.), Sense::drag());
        ui.painter().rect_filled(
            Rect::from_center_size(rect.center(), vec2(42., 3.)),
            2,
            if self.data.locked {
                Color32::GRAY
            } else {
                Color32::WHITE
            },
        );
        if r.dragged() && !self.data.locked {
            let delta = ui.input(|i| i.pointer.delta().y);
            self.data.size[1] = (self.data.size[1] + delta).max(280.);
            ui.ctx().send_viewport_cmd(ViewportCommand::InnerSize(vec2(
                self.data.size[0],
                self.data.size[1],
            )));
            self.changed();
        }
    }
    fn item_row(&mut self, ui: &mut Ui, item: &Item) {
        let (rect, _) = ui.allocate_exact_size(vec2(ui.available_width(), 34.), Sense::hover());
        if rect.contains(
            ui.input(|i| i.pointer.hover_pos())
                .unwrap_or(pos2(-1., -1.)),
        ) && self.dragging.is_none()
        {
            ui.painter()
                .rect_filled(rect, 4, Color32::from_white_alpha(28));
        }
        let del = Rect::from_min_size(pos2(rect.right() - 24., rect.top()), vec2(24., 34.));
        let check = Rect::from_min_size(pos2(del.left() - 25., rect.top()), vec2(25., 34.));
        let date = Rect::from_min_max(
            pos2(check.left() - 85., rect.top()),
            pos2(check.left(), rect.bottom()),
        );
        let title = Rect::from_min_max(rect.min, pos2(date.left() - 3., rect.bottom()));
        if button(ui, del, (&item.id, "delete"), "×", Color32::LIGHT_GRAY, 15.).clicked() {
            self.data.items.retain(|i| i.id != item.id);
            self.changed();
        }
        let cr = ui.interact(check, Id::new((&item.id, "archive")), Sense::click());
        let boxrect = Rect::from_center_size(check.center(), vec2(13., 13.));
        ui.painter()
            .rect_stroke(boxrect, 4, Stroke::new(1., COLORS[4]), StrokeKind::Inside);
        if item.done {
            ui.painter().text(
                check.center(),
                Align2::CENTER_CENTER,
                "✓",
                FontId::proportional(12.),
                COLORS[4],
            );
        }
        if cr.clicked() {
            self.data.archive(&item.id, !item.done);
            self.changed();
        }
        let date_text = if item.done {
            storage::duration(item)
        } else {
            item.created.get(..10).unwrap_or("—").to_string()
        };
        ui.painter().text(
            date.center(),
            Align2::CENTER_CENTER,
            date_text,
            FontId::proportional(11.),
            Color32::from_gray(215),
        );
        let response = ui.interact(title, Id::new((&item.id, "title")), Sense::click_and_drag());
        let painter = ui.painter().with_clip_rect(title);
        painter.text(
            pos2(title.left() + 5., title.center().y),
            Align2::LEFT_CENTER,
            &item.title,
            FontId::proportional(15.),
            if item.done {
                Color32::from_gray(180)
            } else {
                Color32::WHITE
            },
        );
        if response.clicked() {
            self.editing = if self.editing.as_ref() == Some(&item.id) {
                None
            } else {
                Some(item.id.clone())
            };
        }
        if response.drag_started() {
            self.dragging = Some(item.id.clone());
        }
        if self.editing.as_ref() == Some(&item.id) {
            if let Some(record) = self.data.items.iter_mut().find(|i| i.id == item.id) {
                let mut changed = false;
                egui::Frame::NONE
                    .fill(Color32::from_rgba_unmultiplied(27, 49, 54, 105))
                    .corner_radius(9)
                    .inner_margin(10)
                    .show(ui, |ui| {
                        ui.spacing_mut().item_spacing.y = 8.;
                        changed |= ui
                            .add(
                                TextEdit::singleline(&mut record.title)
                                    .frame(egui::Frame::NONE)
                                    .text_color(Color32::from_rgb(215, 247, 237))
                                    .font(FontId::proportional(15.))
                                    .desired_width(f32::INFINITY)
                                    .hint_text("事项标题"),
                            )
                            .changed();
                        ui.separator();
                        changed |= ui
                            .add(
                                TextEdit::multiline(&mut record.description)
                                    .frame(egui::Frame::NONE)
                                    .text_color(Color32::from_rgb(230, 238, 239))
                                    .desired_rows(3)
                                    .desired_width(f32::INFINITY)
                                    .hint_text("写下描述或日记… · 自动保存"),
                            )
                            .changed();
                    });
                if changed {
                    self.changed();
                }
            }
        }
    }
    fn list(&mut self, ui: &mut Ui) {
        let pointer = ui.input(|i| i.pointer.hover_pos());
        self.drop_group = None;
        let area = ScrollArea::vertical()
            .id_salt("items")
            .scroll_bar_visibility(scroll_area::ScrollBarVisibility::AlwaysHidden)
            .auto_shrink([false, false])
            .stick_to_bottom(false)
            .show(ui, |ui| {
                for (idx, group) in self.data.groups.clone().iter().enumerate() {
                    let color = COLORS[idx % COLORS.len()];
                    let start = ui.cursor().top();
                    let mut members: Vec<_> = self
                        .data
                        .items
                        .iter()
                        .filter(|i| &i.group == group)
                        .cloned()
                        .collect();
                    members.sort_by(|a, b| a.created.cmp(&b.created));
                    let archived = members.iter().filter(|i| i.done).count();
                    let active = members.len() - archived;
                    let (rect, _) =
                        ui.allocate_exact_size(vec2(ui.available_width(), 36.), Sense::hover());
                    let hovered = pointer.is_some_and(|p| rect.contains(p));
                    let alpha = if self.selected == *group { 80 } else { 18 }
                        + if hovered { 30 } else { 0 };
                    ui.painter().rect_filled(
                        rect,
                        7,
                        Color32::from_rgba_unmultiplied(color.r(), color.g(), color.b(), alpha),
                    );
                    let del =
                        Rect::from_min_size(pos2(rect.right() - 24., rect.top()), vec2(24., 36.));
                    let ar =
                        Rect::from_min_size(pos2(del.left() - 88., rect.top()), vec2(88., 36.));
                    let ac = Rect::from_min_size(pos2(ar.left() - 64., rect.top()), vec2(64., 36.));
                    let title = Rect::from_min_max(rect.min, pos2(ac.left(), rect.bottom()));
                    if group != "日常"
                        && members.is_empty()
                        && button(ui, del, (group, "delete"), "×", color, 12.).clicked()
                    {
                        self.data.delete_group(group);
                        if self.selected == *group {
                            self.selected = "日常".into();
                        }
                        self.changed();
                    }
                    let archived_response =
                        ui.interact(ar, Id::new((group, "archived")), Sense::click());
                    ui.painter().text(
                        ar.center(),
                        Align2::CENTER_CENTER,
                        format!("archived · {archived}"),
                        FontId::new(
                            11.,
                            if self.archives.contains(group) {
                                FontFamily::Name("bold".into())
                            } else {
                                FontFamily::Proportional
                            },
                        ),
                        color,
                    );
                    if archived_response.clicked() {
                        toggle(&mut self.archives, group);
                    }
                    ui.painter().text(
                        ac.center(),
                        Align2::CENTER_CENTER,
                        format!("active · {active}"),
                        FontId::proportional(11.),
                        color,
                    );
                    let center = pos2(title.left() + 12., title.center().y);
                    ui.painter().circle(
                        center,
                        4.5,
                        if self.closed.contains(group) {
                            Color32::TRANSPARENT
                        } else {
                            color
                        },
                        Stroke::new(1.2, color),
                    );
                    ui.painter().with_clip_rect(title).text(
                        pos2(title.left() + 25., title.center().y),
                        Align2::LEFT_CENTER,
                        group,
                        FontId::proportional(15.),
                        color,
                    );
                    if ui
                        .interact(title, Id::new((group, "toggle")), Sense::click())
                        .clicked()
                    {
                        toggle(&mut self.closed, group);
                        self.selected = group.clone();
                    }
                    if !self.closed.contains(group) {
                        for item in &members {
                            if !item.done || self.archives.contains(group) {
                                self.item_row(ui, item);
                            }
                        }
                    }
                    let group_rect = Rect::from_min_max(
                        pos2(rect.left(), start),
                        pos2(rect.right(), ui.cursor().top()),
                    );
                    if self.dragging.is_some()
                        && pointer
                            .is_some_and(|p| group_rect.contains(p) && ui.clip_rect().contains(p))
                    {
                        self.drop_group = Some(group.clone());
                        ui.painter().rect_stroke(
                            group_rect,
                            7,
                            Stroke::new(1.5, color),
                            StrokeKind::Inside,
                        );
                    }
                    ui.add_space(8.);
                }
            });
        if self.dragging.is_some() {
            if let Some(pos) = pointer {
                if area.inner_rect.contains(pos) {
                    let delta = if pos.y < area.inner_rect.top() + 38. {
                        -9.
                    } else if pos.y > area.inner_rect.bottom() - 38. {
                        9.
                    } else {
                        0.
                    };
                    if delta != 0. {
                        let mut state = area.state;
                        state.offset.y = (state.offset.y + delta).max(0.);
                        state.store(ui.ctx(), area.id);
                        ui.ctx().request_repaint_after(Duration::from_millis(16));
                    }
                }
            }
            if ui.input(|i| i.pointer.any_released()) {
                if let (Some(id), Some(group)) = (self.dragging.take(), self.drop_group.take()) {
                    self.data.move_item(&id, &group);
                    self.selected = group.clone();
                    self.closed.remove(&group);
                    self.changed();
                }
                self.dragging = None;
            }
        }
    }
}
impl eframe::App for Diary {
    fn logic(&mut self, ctx: &Context, _: &mut eframe::Frame) {
        let actions: Vec<_> = self
            .tray
            .as_ref()
            .map(|tray| tray.events.try_iter().collect())
            .unwrap_or_default();
        for action in actions {
            match action {
                tray::Action::Show => self.show(ctx),
                tray::Action::Hide => self.hide(ctx),
                tray::Action::Toggle if self.hidden => self.show(ctx),
                tray::Action::Toggle => self.hide(ctx),
                tray::Action::Quit => self.quit(ctx),
            }
        }
        if ctx.input(|i| i.viewport().close_requested()) && !self.quitting && !self.smoke {
            ctx.send_viewport_cmd(ViewportCommand::CancelClose);
            self.hide(ctx);
        }
    }

    fn clear_color(&self, _: &Visuals) -> [f32; 4] {
        [0.; 4]
    }
    fn ui(&mut self, root_ui: &mut Ui, _frame: &mut eframe::Frame) {
        let ctx = root_ui.ctx().clone();
        self.frames += 1;
        ctx.request_repaint_after(Duration::from_secs(1));
        if self.smoke && self.frames > 3 {
            ctx.send_viewport_cmd(ViewportCommand::Close);
        }
        if let Some(rect) = ctx.input(|i| i.viewport().outer_rect) {
            let pos = [rect.min.x, rect.min.y];
            if self.data.position != Some(pos) {
                self.data.position = Some(pos);
                self.changed();
            }
        }
        egui::Frame::NONE.inner_margin(8).show(root_ui, |ui| {
            self.header(ui);
            if !self.folded {
                let footer_height = 90.;
                let list_height = (ui.available_height() - footer_height).max(40.);
                ui.allocate_ui(vec2(ui.available_width(), list_height), |ui| {
                    ui.set_max_height(list_height);
                    self.list(ui);
                });
                self.footer(ui);
            }
        });
        if self.import_open {
            let mut open = true;
            Window::new("导入旧版日记")
                .open(&mut open)
                .resizable(false)
                .show(&ctx, |ui| {
                    ui.label("填写旧版 entries.json 所在文件夹，原文件不会修改。");
                    ui.text_edit_singleline(&mut self.import_path);
                    if ui.button("导入").clicked() {
                        let mut next = self.data.clone();
                        match storage::import(&PathBuf::from(self.import_path.trim()), &mut next) {
                            Ok(n) => {
                                self.data = next;
                                self.changed();
                                self.notice = format!("已导入 {n} 条事项");
                            }
                            Err(e) => self.error = Some(e),
                        }
                    }
                    ui.label(&self.notice);
                });
            self.import_open = open;
        }
        if let Some(error) = self.error.clone() {
            Window::new("留白 · 提示")
                .collapsible(false)
                .show(&ctx, |ui| {
                    ui.label(error);
                    if ui.button("知道了").clicked() {
                        self.error = None;
                    }
                });
        }
        if self
            .dirty
            .is_some_and(|t| t.elapsed() > Duration::from_millis(400))
        {
            self.flush();
        }
    }
    fn on_exit(&mut self, _: Option<&eframe::glow::Context>) {
        self.flush();
    }
}
#[cfg(windows)]
fn enable_native_transparency(cc: &eframe::CreationContext<'_>) {
    use raw_window_handle::{HasWindowHandle, RawWindowHandle};
    #[repr(C)]
    struct Blur {
        flags: u32,
        enable: i32,
        region: *mut std::ffi::c_void,
        transition: i32,
    }
    #[link(name = "dwmapi")]
    unsafe extern "system" {
        fn DwmEnableBlurBehindWindow(window: *mut std::ffi::c_void, blur: *const Blur) -> i32;
    }
    #[link(name = "gdi32")]
    unsafe extern "system" {
        fn CreateRectRgn(a: i32, b: i32, c: i32, d: i32) -> *mut std::ffi::c_void;
        fn DeleteObject(obj: *mut std::ffi::c_void) -> i32;
    }
    if let Some(window) = cc.winit_window() {
        if let Ok(handle) = window.window_handle() {
            if let RawWindowHandle::Win32(h) = handle.as_raw() {
                unsafe {
                    let region = CreateRectRgn(0, 0, -1, -1);
                    let blur = Blur {
                        flags: 3,
                        enable: 1,
                        region,
                        transition: 0,
                    };
                    DwmEnableBlurBehindWindow(h.hwnd.get() as *mut _, &blur);
                    DeleteObject(region);
                }
            }
        }
    }
}
fn instance_lock() -> std::io::Result<std::fs::File> {
    let dir = storage::data_dir();
    std::fs::create_dir_all(&dir)?;
    let mut options = std::fs::OpenOptions::new();
    options.read(true).write(true).create(true);
    #[cfg(windows)]
    {
        use std::os::windows::fs::OpenOptionsExt;
        options.share_mode(0);
    }
    let file = options.open(dir.join("instance.lock"))?;
    #[cfg(target_os = "linux")]
    {
        use std::os::fd::AsRawFd;
        unsafe extern "C" {
            fn flock(fd: i32, operation: i32) -> i32;
        }
        if unsafe { flock(file.as_raw_fd(), 2 | 4) } != 0 {
            return Err(std::io::Error::last_os_error());
        }
    }
    Ok(file)
}
fn app_icon() -> IconData {
    eframe::icon_data::from_png_bytes(include_bytes!("../assets/icon.png"))
        .expect("bundled application icon")
}
fn main() -> eframe::Result {
    let args: Vec<_> = std::env::args().collect();
    let smoke = args.iter().any(|s| s == "--smoke-test");
    let _instance = if smoke {
        None
    } else {
        match instance_lock() {
            Ok(f) => Some(f),
            Err(_) => return Ok(()),
        }
    };
    let path = storage::data_dir().join("diary.enc");
    if let Some(i) = args.iter().position(|s| s == "--import-legacy") {
        if let Some(dir) = args.get(i + 1) {
            let result = (|| {
                let mut d = storage::load(&path)?;
                let n = storage::import(&PathBuf::from(dir), &mut d)?;
                storage::save(&path, &d)?;
                Ok::<_, String>(n)
            })();
            if let Err(e) = result {
                std::fs::write(storage::data_dir().join("import-error.txt"), e).ok();
                std::process::exit(1);
            }
            return Ok(());
        }
    }
    let options = eframe::NativeOptions {
        viewport: ViewportBuilder::default()
            .with_inner_size([400., 520.])
            .with_min_inner_size([360., 280.])
            .with_decorations(false)
            .with_transparent(true)
            .with_resizable(false)
            .with_window_level(WindowLevel::Normal)
            .with_icon(app_icon()),
        renderer: eframe::Renderer::Glow,
        ..Default::default()
    };
    eframe::run_native(
        "留白",
        options,
        Box::new(move |cc| Ok(Box::new(Diary::new(cc, path, smoke)))),
    )
}
