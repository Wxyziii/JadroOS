#include "decoration.h"

#include <KPluginFactory>

K_PLUGIN_FACTORY_WITH_JSON(JadroDecorationFactory, "../metadata.json", registerPlugin<Jadro::Decoration::Decoration>();)

#include "plugin.moc"
