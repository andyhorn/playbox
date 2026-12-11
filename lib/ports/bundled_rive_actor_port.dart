import 'dart:async';

import 'package:flame/extensions.dart';
import 'package:flame_rive/flame_rive.dart'
    show
        Artboard,
        DataType,
        Factory,
        File,
        RiveComponent,
        RiveNative,
        StateMachine,
        ViewModel,
        ViewModelInstance,
        ViewModelInstanceBoolean,
        ViewModelInstanceNumber,
        ViewModelInstanceString,
        ViewModelInstanceTrigger;
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:playbox/ports/rive_actor_port.dart';

/// Loads Rive Actors from bundled `.riv` assets through the Rive runtime.
///
/// This is the only file that imports `package:rive` or `package:flame_rive`.
class BundledRiveActorPort implements RiveActorPort {
  const BundledRiveActorPort._();

  static const Duration _initTimeout = Duration(seconds: 3);

  /// Initializes the Rive runtime and returns a port backed by it, or a
  /// [NoRiveActorPort] when the runtime is unavailable.
  static Future<RiveActorPort> create() {
    final completer = Completer<RiveActorPort>();
    void completeFallback(Object error) {
      if (!completer.isCompleted) {
        debugPrint('[rive] RiveNative.init failed ($error); using fallbacks.');
        completer.complete(const NoRiveActorPort());
      }
    }

    runZonedGuarded(
      () async {
        try {
          final ready = await RiveNative.init().timeout(_initTimeout);
          if (!ready) {
            debugPrint(
              '[rive] RiveNative.init returned false; using fallbacks.',
            );
            if (!completer.isCompleted) {
              completer.complete(const NoRiveActorPort());
            }
            return;
          }
          _requireFlutterFactory();
          if (!completer.isCompleted) {
            completer.complete(const BundledRiveActorPort._());
          }
        } on Object catch (error) {
          completeFallback(error);
        }
      },
      (error, _) => completeFallback(error),
    );
    return completer.future;
  }

  // init() can report true even when the native library is missing; the
  // first factory lookup is what throws in that case.
  static void _requireFlutterFactory() => Factory.flutter;

  @override
  Future<LoadedRiveActor?> load(RiveActorContract contract) async {
    final resources = _RiveResources();
    try {
      final actor = await _loadInto(resources, contract);
      if (actor == null) {
        resources.dispose();
      }
      return actor;
    } on Object catch (error) {
      debugPrint('[rive] ${contract.assetPath}: load failed ($error).');
      resources.dispose();
      return null;
    }
  }

  Future<LoadedRiveActor?> _loadInto(
    _RiveResources resources,
    RiveActorContract contract,
  ) async {
    final path = contract.assetPath;
    final file = await File.asset(path, riveFactory: Factory.flutter);
    if (file == null) {
      debugPrint('[rive] $path: asset could not be read.');
      return null;
    }
    resources.file = file;

    final artboard = file.artboard(contract.artboard);
    if (artboard == null) {
      debugPrint('[rive] $path: artboard "${contract.artboard}" missing.');
      return null;
    }
    resources.artboard = artboard;
    final expected = contract.artboardSize;
    if (artboard.width != expected.width ||
        artboard.height != expected.height) {
      debugPrint(
        '[rive] $path: artboard is ${artboard.width}x${artboard.height}, '
        'expected ${expected.width}x${expected.height}.',
      );
      return null;
    }

    final stateMachine = artboard.stateMachine(contract.stateMachine);
    if (stateMachine == null) {
      debugPrint(
        '[rive] $path: state machine "${contract.stateMachine}" missing.',
      );
      return null;
    }
    resources.stateMachine = stateMachine;

    final viewModel = file.viewModelByName(contract.viewModel);
    if (viewModel == null) {
      debugPrint('[rive] $path: view model "${contract.viewModel}" missing.');
      return null;
    }
    resources.viewModel = viewModel;

    if (!_hasProperties(path, viewModel, contract.properties)) {
      return null;
    }

    final instance = viewModel.createDefaultInstance();
    if (instance == null) {
      debugPrint('[rive] $path: default view-model instance missing.');
      return null;
    }
    resources.instance = instance;

    final binding = _RiveBinding.tryCreate(
      path: path,
      instance: instance,
      stateMachine: stateMachine,
      resources: resources,
      contract: contract,
    );
    if (binding == null) {
      return null;
    }

    stateMachine.bindViewModelInstance(instance);
    final size = contract.artboardSize;
    final component = RiveComponent(
      artboard: artboard,
      stateMachine: stateMachine,
      size: Vector2(size.width, size.height),
    );
    return LoadedRiveActor(component, binding);
  }

  bool _hasProperties(
    String path,
    ViewModel viewModel,
    List<RivePropertySpec> specs,
  ) {
    final types = {
      for (final property in viewModel.properties) property.name: property.type,
    };
    for (final spec in specs) {
      final type = types[spec.name];
      if (type == null) {
        debugPrint('[rive] $path: property "${spec.name}" missing.');
        return false;
      }
      if (type != _dataTypeFor(spec.type)) {
        debugPrint(
          '[rive] $path: property "${spec.name}" has type $type, '
          'expected ${spec.type.name}.',
        );
        return false;
      }
    }
    return true;
  }

  static DataType _dataTypeFor(RivePropertyType type) {
    return switch (type) {
      RivePropertyType.boolean => DataType.boolean,
      RivePropertyType.number => DataType.number,
      RivePropertyType.string => DataType.string,
      RivePropertyType.trigger => DataType.trigger,
    };
  }
}

class _RiveResources {
  File? file;
  Artboard? artboard;
  StateMachine? stateMachine;
  ViewModel? viewModel;
  ViewModelInstance? instance;
  bool _disposed = false;

  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    instance?.dispose();
    stateMachine?.dispose();
    artboard?.dispose();
    viewModel?.dispose();
    file?.dispose();
  }
}

class _RiveBinding implements RiveActorBinding {
  _RiveBinding._(this._resources, this._stateMachine, this._accessors);

  static _RiveBinding? tryCreate({
    required String path,
    required ViewModelInstance instance,
    required StateMachine stateMachine,
    required _RiveResources resources,
    required RiveActorContract contract,
  }) {
    final accessors = <String, Object>{};
    for (final spec in contract.properties) {
      final accessor = switch (spec.type) {
        RivePropertyType.boolean => instance.boolean(spec.name),
        RivePropertyType.number => instance.number(spec.name),
        RivePropertyType.string => instance.string(spec.name),
        RivePropertyType.trigger => instance.trigger(spec.name),
      };
      if (accessor == null) {
        debugPrint('[rive] $path: property "${spec.name}" has no accessor.');
        return null;
      }
      accessors[spec.name] = accessor;
    }
    return _RiveBinding._(resources, stateMachine, accessors);
  }

  final _RiveResources _resources;
  final StateMachine _stateMachine;
  final Map<String, Object> _accessors;

  @override
  void setBool(String name, bool value) =>
      (_accessors[name]! as ViewModelInstanceBoolean).value = value;

  @override
  void setNumber(String name, double value) =>
      (_accessors[name]! as ViewModelInstanceNumber).value = value;

  @override
  void setString(String name, String value) =>
      (_accessors[name]! as ViewModelInstanceString).value = value;

  @override
  void fire(String trigger) =>
      (_accessors[trigger]! as ViewModelInstanceTrigger).trigger();

  @override
  void apply() => _stateMachine.advanceAndApply(0);

  @override
  void dispose() => _resources.dispose();
}
