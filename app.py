"""A small local desktop diary. Run with the project's comfyenv interpreter."""
import json
import os
import tkinter as tk
from tkinter import messagebox, simpledialog
from pathlib import Path
from datetime import date, timedelta
from uuid import uuid4

BG = '#18202e'
PANEL = '#222d3e'
FG = '#edf2fa'
MUTED = '#98abc5'
ACCENT = '#9ce3ca'
DATA = Path(__file__).with_name('entries.json')


class Diary:
    def __init__(self, root):
        self.root = root
        self.data = {'projects': []}
        if DATA.exists():
            try:
                self.data = json.loads(DATA.read_text(encoding='utf-8'))
            except (ValueError, OSError) as exc:
                messagebox.showerror('无法读取日记', f'原始文件已保留，请检查 {DATA}\n{exc}')
                root.destroy()
                return
        self.day = date.today()
        self.current = None
        root.title('留白 · 桌面日记')
        root.geometry('880x600')
        root.overrideredirect(True)
        root.configure(bg='#ff00ff')
        root.wm_attributes('-transparentcolor', '#ff00ff')
        root.wm_attributes('-alpha', .94)
        self.canvas = tk.Canvas(root, bg='#ff00ff', highlightthickness=0)
        self.canvas.pack(fill='both', expand=True)
        self.canvas.create_polygon(30, 0, 850, 0, 880, 0, 880, 30, 880, 570,
                                   880, 600, 850, 600, 30, 600, 0, 600, 0, 570,
                                   0, 30, 0, 0, smooth=True, fill=BG)
        self.body = tk.Frame(self.canvas, bg=BG)
        self.canvas.create_window(22, 20, window=self.body, anchor='nw', width=836, height=558)
        header = tk.Frame(self.body, bg=BG)
        header.pack(fill='x', pady=(0, 20))
        title = self.label(header, '留白  /  DAILY NOTES', font=('Microsoft YaHei UI', 14, 'bold'))
        title.pack(side='left')
        for w in (header, title):
            w.bind('<ButtonPress-1>', self.drag_start)
            w.bind('<B1-Motion>', self.drag)
        self.button(header, '关闭', root.destroy).pack(side='right')
        self.pin = tk.BooleanVar()
        tk.Checkbutton(header, text='置顶', variable=self.pin, command=lambda: root.attributes('-topmost', self.pin.get()),
                       bg=BG, fg=MUTED, selectcolor=PANEL, activebackground=BG).pack(side='right', padx=12)
        tk.Scale(header, from_=65, to=100, orient='horizontal', length=90, showvalue=False,
                 bg=BG, troughcolor=PANEL, highlightthickness=0, command=lambda v: root.attributes('-alpha', int(v)/100)).pack(side='right')
        # Set opacity after widget initialization, since Scale starts at its minimum.
        header.winfo_children()[-1].set(94)
        self.label(header, '透明度', fg=MUTED).pack(side='right')
        main = tk.Frame(self.body, bg=BG)
        main.pack(fill='both', expand=True)
        side = tk.Frame(main, bg=BG, width=190)
        side.pack(side='left', fill='y', padx=(0, 24))
        side.pack_propagate(False)
        self.label(side, 'PROJECTS', fg=MUTED).pack(anchor='w', pady=(0, 12))
        self.projects = tk.Listbox(side, bg=PANEL, fg=FG, selectbackground='#40576c',
                                   borderwidth=0, highlightthickness=0, font=('Microsoft YaHei UI', 11), exportselection=False)
        self.projects.pack(fill='both', expand=True)
        self.projects.bind('<<ListboxSelect>>', self.select)
        self.button(side, '+ 新建项目', self.add_project).pack(fill='x', pady=(12, 6))
        self.button(side, '重命名项目', self.rename).pack(fill='x')
        right = tk.Frame(main, bg=BG)
        right.pack(side='left', fill='both', expand=True)
        dates = tk.Frame(right, bg=BG)
        dates.pack(fill='x')
        self.button(dates, '‹', lambda: self.change_day(-1)).pack(side='left')
        self.date_label = self.label(dates, '', font=('Microsoft YaHei UI', 16, 'bold'))
        self.date_label.pack(side='left', padx=14)
        self.button(dates, '›', lambda: self.change_day(1)).pack(side='left')
        self.button(dates, '今天', self.today).pack(side='right')
        self.status = self.label(right, '', fg=MUTED)
        self.status.pack(anchor='w', pady=12)
        area = tk.Frame(right, bg=BG)
        area.pack(fill='both', expand=True)
        self.scroll = tk.Canvas(area, bg=BG, highlightthickness=0)
        bar = tk.Scrollbar(area, command=self.scroll.yview)
        bar.pack(side='right', fill='y')
        self.scroll.pack(side='left', fill='both', expand=True)
        self.scroll.configure(yscrollcommand=bar.set)
        self.tasks = tk.Frame(self.scroll, bg=BG)
        wid = self.scroll.create_window(0, 0, window=self.tasks, anchor='nw')
        self.tasks.bind('<Configure>', lambda e: self.scroll.configure(scrollregion=self.scroll.bbox('all')))
        self.scroll.bind('<Configure>', lambda e: self.scroll.itemconfigure(wid, width=e.width))
        root.bind('<MouseWheel>', lambda e: self.scroll.yview_scroll(-int(e.delta / 120), 'units'))
        self.button(right, '+ 添加子任务 / 日记', self.editor).pack(fill='x', pady=(12, 0))
        self.refresh_projects()
        self.render()

    def label(self, parent, text, **kw):
        return tk.Label(parent, text=text, bg=BG, fg=kw.pop('fg', FG), font=kw.pop('font', ('Microsoft YaHei UI', 10)), **kw)

    def button(self, parent, text, command):
        return tk.Button(parent, text=text, command=command, bg=PANEL, fg=ACCENT, activebackground='#35485b',
                         activeforeground=FG, relief='flat', borderwidth=0, padx=12, pady=7, cursor='hand2')

    def drag_start(self, e):
        self.offset = (e.x_root-self.root.winfo_x(), e.y_root-self.root.winfo_y())

    def drag(self, e):
        self.root.geometry(f'+{e.x_root-self.offset[0]}+{e.y_root-self.offset[1]}')

    def save(self):
        temp = DATA.with_suffix('.tmp')
        try:
            temp.write_text(json.dumps(self.data, ensure_ascii=False, indent=2), encoding='utf-8')
            os.replace(temp, DATA)
        except OSError as exc:
            messagebox.showerror('保存失败', str(exc))

    def refresh_projects(self):
        self.projects.delete(0, 'end')
        for p in self.data['projects']:
            self.projects.insert('end', p['name'])
        if self.current is None and self.data['projects']:
            self.current = self.data['projects'][0]
        if self.current:
            self.projects.selection_set(self.data['projects'].index(self.current))

    def select(self, _):
        if self.projects.curselection():
            self.current = self.data['projects'][self.projects.curselection()[0]]
            self.render()

    def add_project(self):
        name = simpledialog.askstring('新建项目', '项目名称', parent=self.root)
        if name and name.strip():
            self.current = {'id': uuid4().hex, 'name': name.strip(), 'tasks': []}
            self.data['projects'].append(self.current)
            self.save()
            self.refresh_projects()
            self.render()

    def rename(self):
        if self.current:
            name = simpledialog.askstring('重命名', '项目名称', initialvalue=self.current['name'], parent=self.root)
            if name and name.strip():
                self.current['name'] = name.strip()
                self.save()
                self.refresh_projects()
                self.render()

    def change_day(self, n):
        self.day += timedelta(days=n)
        self.render()

    def today(self):
        self.day = date.today()
        self.render()

    def render(self):
        self.date_label.config(text=self.day.strftime('%Y / %m / %d'))
        for child in self.tasks.winfo_children():
            child.destroy()
        tasks = [t for t in self.current['tasks'] if t['date'] == self.day.isoformat()] if self.current else []
        self.status.config(text=f"{self.current['name']}  ·  {sum(t['done'] for t in tasks)} / {len(tasks)} 已完成" if self.current else '新建一个项目，开始记录你的今天。')
        if not tasks:
            self.label(self.tasks, '给今天留一点记录。\n\n点击下方添加任务，描述里也可以写日记。', fg=MUTED, justify='left').pack(anchor='w', pady=40)
        for task in tasks:
            card = tk.Frame(self.tasks, bg=PANEL, padx=14, pady=12)
            card.pack(fill='x', pady=(0, 10))
            var = tk.BooleanVar(value=task['done'])
            def toggle(t=task, v=var):
                t['done'] = v.get()
                self.save()
                self.render()
            tk.Checkbutton(card, variable=var, command=toggle, bg=PANEL, selectcolor=BG,
                           activebackground=PANEL, fg=ACCENT).pack(side='right', padx=(10, 0))
            text = tk.Frame(card, bg=PANEL)
            text.pack(side='left', fill='x', expand=True)
            title = tk.Label(text, text=task['title'], bg=PANEL, fg=MUTED if task['done'] else FG,
                             font=('Microsoft YaHei UI', 11, 'overstrike' if task['done'] else 'bold'), anchor='w', wraplength=400, justify='left')
            title.pack(anchor='w')
            if task['description']:
                tk.Label(text, text=task['description'], bg=PANEL, fg=MUTED, wraplength=400,
                         justify='left', anchor='w').pack(anchor='w', pady=(6, 0))
            title.bind('<Double-Button-1>', lambda e, t=task: self.editor(t))
            self.button(text, '编辑', lambda t=task: self.editor(t)).pack(anchor='w', pady=(6, 0))

    def editor(self, task=None):
        if not self.current:
            self.add_project()
            if not self.current:
                return
        win = tk.Toplevel(self.root)
        win.title('编辑记录' if task else '添加记录')
        win.geometry('460x370')
        win.configure(bg=BG)
        win.transient(self.root)
        win.grab_set()
        self.label(win, '子任务标题').pack(anchor='w', padx=20, pady=(20, 8))
        title = tk.Entry(win, bg=PANEL, fg=FG, insertbackground=FG, relief='flat', font=('Microsoft YaHei UI', 12))
        title.pack(fill='x', padx=20, ipady=8)
        title.insert(0, task['title'] if task else '')
        self.label(win, '描述 / 今日记录').pack(anchor='w', padx=20, pady=(16, 8))
        desc = tk.Text(win, bg=PANEL, fg=FG, insertbackground=FG, relief='flat', height=7, wrap='word')
        desc.pack(fill='both', expand=True, padx=20)
        desc.insert('1.0', task['description'] if task else '')
        def commit():
            if not title.get().strip():
                title.focus_set()
                return
            record = task if task is not None else {'id': uuid4().hex, 'date': self.day.isoformat(), 'done': False}
            record.update(title=title.get().strip(), description=desc.get('1.0', 'end-1c').strip())
            if task is None:
                self.current['tasks'].append(record)
            self.save()
            win.destroy()
            self.render()
        actions = tk.Frame(win, bg=BG)
        actions.pack(fill='x', padx=20, pady=16)
        self.button(actions, '保存记录', commit).pack(side='right')
        if task:
            def remove():
                if messagebox.askyesno('删除记录', '确定删除这条记录？', parent=win):
                    self.current['tasks'].remove(task)
                    self.save()
                    win.destroy()
                    self.render()
            self.button(actions, '删除', remove).pack(side='left')
        title.focus_set()


class CompactDiary(Diary):
    def __init__(self, root):
        self.root, self.day, self.current = root, date.today(), None
        self.data = {'projects': []}
        if DATA.exists():
            self.data = json.loads(DATA.read_text(encoding='utf-8'))
        root.title('留白 · 日记')
        root.geometry('+100+100')
        root.overrideredirect(True)
        root.configure(bg='#ff00ff')
        root.attributes('-transparentcolor', '#ff00ff')
        root.attributes('-topmost', True)
        self.body = tk.Frame(root, bg='#ff00ff')
        self.body.pack(fill='both', expand=True, padx=6, pady=4)
        menu = tk.Menu(root, tearoff=False)
        menu.add_command(label='前一天', command=lambda: self.change_day(-1))
        menu.add_command(label='后一天', command=lambda: self.change_day(1))
        menu.add_command(label='今天', command=self.today)
        menu.add_command(label='关闭', command=root.destroy)
        root.bind('<Button-3>', lambda e: menu.tk_popup(e.x_root, e.y_root))
        self.render()

    def refresh_projects(self):
        pass

    def render(self):
        for w in self.body.winfo_children():
            w.destroy()
        def label(parent, text, color=FG):
            return tk.Label(parent, text=text, bg='#ff00ff', fg=color, font=('Microsoft YaHei UI', 10), justify='left', anchor='w', wraplength=225)
        header = label(self.body, self.day.strftime('%m / %d') + ' · 日记', MUTED)
        header.pack(fill='x')
        header.bind('<ButtonPress-1>', self.drag_start)
        header.bind('<B1-Motion>', self.drag)
        for p in self.data['projects']:
            tasks = [t for t in p['tasks'] if t['date'] == self.day.isoformat()]
            if not tasks:
                continue
            label(self.body, p['name'], ACCENT).pack(fill='x', pady=(6, 0))
            for t in tasks:
                row = tk.Frame(self.body, bg='#ff00ff')
                row.pack(fill='x', pady=2)
                check = label(row, '☑' if t['done'] else '☐', ACCENT)
                check.pack(side='right', anchor='n')
                def toggle(e, task=t):
                    task['done'] = not task['done']
                    self.save()
                    self.render()
                check.bind('<Button-1>', toggle)
                text = t['title'] + ('\n' + t['description'] if t['description'] else '')
                entry = label(row, text, MUTED if t['done'] else FG)
                entry.pack(side='left')
                def edit(e, project=p, task=t):
                    self.current = project
                    self.editor(task)
                entry.bind('<Double-Button-1>', edit)
        new = label(self.body, '＋ 新建', ACCENT)
        new.pack(fill='x', pady=(6, 0))
        new.bind('<Button-1>', lambda e: self.new_record())
        self.root.update_idletasks()
        self.root.geometry(f'270x{self.body.winfo_reqheight()+8}')

    def new_record(self):
        name = simpledialog.askstring('新建', '项目名称（输入已有名称可继续添加）', initialvalue=self.current['name'] if self.current else '日常', parent=self.root)
        if not name or not name.strip():
            return
        name = name.strip()
        self.current = next((p for p in self.data['projects'] if p['name'] == name), None)
        if self.current is None:
            self.current = {'id': uuid4().hex, 'name': name, 'tasks': []}
            self.data['projects'].append(self.current)
        self.editor()


if __name__ == '__main__':
    root = tk.Tk()
    CompactDiary(root)
    root.mainloop()
