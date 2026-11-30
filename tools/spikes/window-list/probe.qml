import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import org.kde.taskmanager as TaskManager

ShellRoot {
    id: root

    function rows(model: var): list<var> {
        const roles = TaskManager.AbstractTasksModel;
        const rows = [];
        for (let row = 0; row < model.count; row++) {
            const index = model.index(row, 0);
            const screen = model.data(index, roles.ScreenGeometry);
            rows.push({
                title: model.data(index, Qt.DisplayRole),
                appId: model.data(index, roles.AppId),
                appName: model.data(index, roles.AppName),
                active: model.data(index, roles.IsActive),
                minimized: model.data(index, roles.IsMinimized),
                screen: [screen.x, screen.y, screen.width, screen.height]
            });
        }
        return rows;
    }

    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        sortMode: TaskManager.TasksModel.SortLastActivated
    }

    TaskManager.TasksModel {
        id: screenTasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        filterByScreen: true
    }

    IpcHandler {
        target: "spike"

        function snapshot(): string {
            return JSON.stringify({
                tasks: root.rows(tasks),
                activeTitle: tasks.data(tasks.activeTask, Qt.DisplayRole) ?? null,
                screenTasks: root.rows(screenTasks),
                screens: Quickshell.screens.map(screen => ({
                    name: screen.name,
                    geometry: [screen.x, screen.y, screen.width, screen.height]
                })),
                quickshellToplevels: ToplevelManager.toplevels.values.length
            });
        }

        function filter(output: int): void {
            const screen = Quickshell.screens[output];
            screenTasks.screenGeometry = Qt.rect(screen.x, screen.y, screen.width, screen.height);
        }

        function request(action: string, title: string): string {
            for (let row = 0; row < tasks.count; row++) {
                const index = tasks.index(row, 0);
                if (tasks.data(index, Qt.DisplayRole) !== title)
                    continue;
                switch (action) {
                case "activate": tasks.requestActivate(index); break;
                case "minimize": tasks.requestToggleMinimized(index); break;
                case "close": tasks.requestClose(index); break;
                default: return "unknown action";
                }
                return "requested";
            }
            return "window missing";
        }
    }
}
