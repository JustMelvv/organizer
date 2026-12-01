import 'package:material_ui/material_ui.dart';

/// Descriptor for a top-level application module (`today`, `tasks`, `habits`,
/// and future Life OS modules such as `goals` and `health`).
@immutable
class AppModuleDescriptor {
  final String id;
  final String label;
  final String routePath;
  final IconData icon;
  final IconData activeIcon;
  final int branchIndex;

  const AppModuleDescriptor({
    required this.id,
    required this.label,
    required this.routePath,
    required this.icon,
    required this.activeIcon,
    required this.branchIndex,
  });
}

/// Registry of active v1 modules plus reserved extension slot for Life OS.
abstract final class AppModuleRegistry {
  static const List<AppModuleDescriptor> coreModules = <AppModuleDescriptor>[
    AppModuleDescriptor(
      id: 'today',
      label: 'Сегодня',
      routePath: '/today',
      icon: Icons.wb_sunny_rounded,
      activeIcon: Icons.wb_sunny_rounded,
      branchIndex: 0,
    ),
    AppModuleDescriptor(
      id: 'tasks',
      label: 'Задачи',
      routePath: '/tasks',
      icon: Icons.check_circle_outline_rounded,
      activeIcon: Icons.check_circle_rounded,
      branchIndex: 1,
    ),
    AppModuleDescriptor(
      id: 'habits',
      label: 'Привычки',
      routePath: '/habits',
      icon: Icons.grid_view_rounded,
      activeIcon: Icons.grid_view_rounded,
      branchIndex: 2,
    ),
  ];

  /// Phase 4 Life OS extension modules (`Цели и ревью`, `Здоровье и состояние`).
  static const List<AppModuleDescriptor> extensionModules =
      <AppModuleDescriptor>[
    AppModuleDescriptor(
      id: 'goals',
      label: 'Цели',
      routePath: '/goals',
      icon: Icons.flag_rounded,
      activeIcon: Icons.flag_rounded,
      branchIndex: 4,
    ),
    AppModuleDescriptor(
      id: 'health',
      label: 'Здоровье',
      routePath: '/health',
      icon: Icons.favorite_outline_rounded,
      activeIcon: Icons.favorite_rounded,
      branchIndex: 5,
    ),
  ];

  static List<AppModuleDescriptor> get allModules => <AppModuleDescriptor>[
        ...coreModules,
        ...extensionModules,
      ];
}
