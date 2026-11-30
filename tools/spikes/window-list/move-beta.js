// Test setup for the two-output nested session.
const beta = workspace.windowList().find(window => window.caption === "Beta");
const secondOutput = workspace.screens[1];
if (beta && secondOutput) {
    workspace.sendClientToScreen(beta, secondOutput);
}
