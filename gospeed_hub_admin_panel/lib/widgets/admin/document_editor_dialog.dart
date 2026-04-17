import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../services/admin/master_data_service.dart';
import '../../../services/toast_service.dart';

enum FirestoreDataType { auto, string, int64, double, boolean, map, array, isNull, timestamp }

class GenericDocumentEditorDialog extends StatefulWidget {
  final String collection;
  final String documentId;
  final Map<String, dynamic> initialData;
  final String title;
  final List<String> readonlyFields;
  final Future<void> Function(Map<String, dynamic> data, List<String> deletions)? onSave;

  const GenericDocumentEditorDialog({
    super.key,
    required this.collection,
    required this.documentId,
    required this.initialData,
    this.title = 'Document Editor',
    this.readonlyFields = const [],
    this.onSave,
  });

  @override
  State<GenericDocumentEditorDialog> createState() => _GenericDocumentEditorDialogState();
}

class _GenericDocumentEditorDialogState extends State<GenericDocumentEditorDialog> {
  final MasterDataService _masterService = Get.find<MasterDataService>();
  late Map<String, dynamic> _data;
  final List<String> _deletions = [];
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _data = Map<String, dynamic>.from(widget.initialData);
  }

  FirestoreDataType _getFirestoreType(dynamic value) {
    if (value == null) return FirestoreDataType.isNull;
    if (value is bool) return FirestoreDataType.boolean;
    if (value is int) return FirestoreDataType.int64;
    if (value is double) return FirestoreDataType.double;
    if (value is Map) return FirestoreDataType.map;
    if (value is List) return FirestoreDataType.array;
    if (value is String) {
      if (RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}.*Z$').hasMatch(value)) {
        return FirestoreDataType.timestamp;
      }
      return FirestoreDataType.string;
    }
    return FirestoreDataType.string;
  }

  FirestoreDataType _autoDetectType(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return FirestoreDataType.string;
    
    final lower = trimmed.toLowerCase();
    if (lower == 'true' || lower == 'false') return FirestoreDataType.boolean;
    if (lower == 'null') return FirestoreDataType.isNull;
    
    // Check for digits (with possible sign)
    if (RegExp(r'^-?\d+$').hasMatch(trimmed)) return FirestoreDataType.int64;
    
    // Check for double
    if (RegExp(r'^-?\d+\.\d+$').hasMatch(trimmed)) return FirestoreDataType.double;
    
    // ISO Timestamp
    if (RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}.*Z$').hasMatch(trimmed)) {
      return FirestoreDataType.timestamp;
    }

    // JSON Map or Array
    if ((trimmed.startsWith('{') && trimmed.endsWith('}')) || (trimmed.startsWith('[') && trimmed.endsWith(']'))) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map) return FirestoreDataType.map;
        if (decoded is List) return FirestoreDataType.array;
      } catch (_) {}
    }

    return FirestoreDataType.string;
  }

  String _getTypeLabel(dynamic value) {
    final type = _getFirestoreType(value);
    switch (type) {
      case FirestoreDataType.isNull: return 'Empty (null)';
      case FirestoreDataType.int64: return 'Number (Integer)';
      case FirestoreDataType.double: return 'Number (Decimal)';
      case FirestoreDataType.boolean: return 'Toggle (Yes/No)';
      case FirestoreDataType.map: return 'Map (Object)';
      case FirestoreDataType.array: return 'Array (List)';
      case FirestoreDataType.timestamp: return 'Date & Time';
      case FirestoreDataType.string: return 'Text';
      default: return type.name;
    }
  }

  IconData _getTypeIcon(dynamic value) {
    final type = _getFirestoreType(value);
    switch (type) {
      case FirestoreDataType.string: return Icons.text_fields;
      case FirestoreDataType.int64: return Icons.numbers;
      case FirestoreDataType.double: return Icons.calculate_outlined;
      case FirestoreDataType.boolean: return Icons.toggle_on_outlined;
      case FirestoreDataType.map: return Icons.account_tree_outlined;
      case FirestoreDataType.array: return Icons.format_list_bulleted;
      case FirestoreDataType.isNull: return Icons.not_interested;
      case FirestoreDataType.timestamp: return Icons.calendar_today_outlined;
      default: return Icons.help_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    final visibleFields = _data.keys.where((k) => !_deletions.contains(k)).toList()..sort();

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: 700,
        height: 800,
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            _buildHeader(),
            const Divider(),
            Expanded(
              child: ListView.builder(
                itemCount: visibleFields.length,
                itemBuilder: (context, index) {
                  final key = visibleFields[index];
                  final value = _data[key];
                  return _buildFieldRow(key, value);
                },
              ),
            ),
            const Divider(),
            _buildFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        const Icon(Icons.storage, color: Colors.blue),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              Text('Collection: ${widget.collection} | ID: ${widget.documentId}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey)),
            ],
          ),
        ),
        TextButton.icon(
          onPressed: _showAddFieldDialog,
          icon: const Icon(Icons.add),
          label: const Text('Add field'),
        ),
        IconButton(
          onPressed: () => Get.back(),
          icon: const Icon(Icons.close),
        ),
      ],
    );
  }

  Widget _buildFieldRow(String key, dynamic value) {
    final typeLabel = _getTypeLabel(value);
    final typeIcon = _getTypeIcon(value);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.grey[100]!)),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(key, style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.black87)),
                Row(
                  children: [
                    Icon(typeIcon, size: 12, color: Colors.grey),
                    const SizedBox(width: 4),
                    Text(typeLabel, style: const TextStyle(fontSize: 11, color: Colors.grey)),
                  ],
                ),
              ],
            ),
          ),
          const Text('=', style: TextStyle(color: Colors.grey)),
          const SizedBox(width: 16),
          Expanded(
            flex: 5,
            child: _buildValueDisplay(value),
          ),
          if (!widget.readonlyFields.contains(key)) ...[
            IconButton(
              icon: const Icon(Icons.edit_outlined, size: 20, color: Colors.grey),
              onPressed: () => _editField(key, value),
              tooltip: 'Edit field',
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 20, color: Colors.redAccent),
              onPressed: () => _confirmDeleteField(key),
              tooltip: 'Delete field',
            ),
          ] else
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12.0),
              child: Icon(Icons.lock_outline, size: 18, color: Colors.grey),
            ),
        ],
      ),
    );
  }

  Widget _buildValueDisplay(dynamic value) {
    if (value is Map || value is List) {
      final bool isEmpty = (value is Map && value.isEmpty) || (value is List && value.isEmpty);
      
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isEmpty ? Colors.orange[50] : Colors.grey[50],
          borderRadius: BorderRadius.circular(4),
          border: isEmpty ? Border.all(color: Colors.orange[100]!) : null,
        ),
        child: Text(
          isEmpty 
            ? (value is Map ? '(Empty Map)' : '(Empty List)')
            : jsonEncode(value),
          style: TextStyle(
            fontSize: 12, 
            fontFamily: isEmpty ? null : 'monospace', 
            color: isEmpty ? Colors.orange[800] : Colors.indigo,
            fontStyle: isEmpty ? FontStyle.italic : null,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }
    
    return Text(
      _formatValue(value),
      style: TextStyle(
        color: value is String ? Colors.green[800] : Colors.blue[800],
        fontFamily: (value is num || value == null) ? 'Courier' : null,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  String _formatValue(dynamic value) {
    if (value == null) return 'Empty';
    if (value is bool) return value ? 'Yes' : 'No';
    if (value is String) {
      if (value.isEmpty) return 'Empty';
      if (RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}.*Z$').hasMatch(value)) {
        final dt = DateTime.parse(value);
        return DateFormat('MMM dd, yyyy HH:mm:ss').format(dt);
      }
      return '"$value"';
    }
    return value.toString();
  }

  Widget _buildFooter() {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TextButton(
            onPressed: _isSaving ? null : () => Get.back(),
            child: const Text('Cancel'),
          ),
          const SizedBox(width: 12),
          ElevatedButton(
            onPressed: _isSaving ? null : _saveChanges,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue[700],
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            child: _isSaving
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('Save Changes'),
          ),
        ],
      ),
    );
  }

  void _showAddFieldDialog() {
    String newKey = '';
    FirestoreDataType selectedType = FirestoreDataType.auto;
    dynamic currentValue = '';
    FirestoreDataType detectedType = FirestoreDataType.string;

    final TextEditingController valueController = TextEditingController(text: currentValue?.toString() ?? '');

    Get.dialog(
      StatefulBuilder(
        builder: (context, setDialogState) {
          if (selectedType == FirestoreDataType.auto) {
            detectedType = _autoDetectType(currentValue.toString());
          } else {
            detectedType = selectedType;
          }

          return AlertDialog(
            title: const Text('Add new field'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    decoration: const InputDecoration(labelText: 'Field name', border: OutlineInputBorder()),
                    onChanged: (val) => newKey = val,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<FirestoreDataType>(
                    value: selectedType,
                    decoration: const InputDecoration(labelText: 'Type Selection', border: OutlineInputBorder()),
                    items: FirestoreDataType.values.map((t) {
                      String label = t.name;
                      if (t == FirestoreDataType.isNull) label = 'Empty (null)';
                      if (t == FirestoreDataType.int64) label = 'Integer';
                      if (t == FirestoreDataType.auto) label = 'Auto detect';
                      if (t == FirestoreDataType.boolean) label = 'Boolean (Yes/No)';
                      return DropdownMenuItem(value: t, child: Text(label));
                    }).toList(),
                    onChanged: (val) => setDialogState(() {
                      selectedType = val!;
                      currentValue = _getDefaultValueForType(selectedType);
                      valueController.text = currentValue?.toString() ?? '';
                    }),
                  ),
                  const SizedBox(height: 16),
                  _buildValueInput(selectedType, currentValue, (val) {
                    currentValue = val;
                    if (selectedType == FirestoreDataType.auto) {
                      setDialogState(() => detectedType = _autoDetectType(val.toString()));
                    }
                  }, setDialogState, controller: valueController),
                  if (selectedType == FirestoreDataType.auto) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.blue[50],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.blue[100]!),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.lightbulb_outline, size: 14, color: Colors.blue),
                          const SizedBox(width: 6),
                          Text(
                            'Detected: ${detectedType == FirestoreDataType.isNull ? 'Empty (null)' : (detectedType == FirestoreDataType.int64 ? 'Integer' : (detectedType == FirestoreDataType.boolean ? 'Boolean (Yes/No)' : detectedType.name))}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.blue),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () {
                  if (newKey.isEmpty) {
                    ToastService.showError('Field name cannot be empty');
                    return;
                  }
                  
                  final finalValue = selectedType == FirestoreDataType.auto 
                      ? _parseTypedValue(detectedType, currentValue.toString())
                      : _parseTypedValue(selectedType, currentValue);

                  if ((selectedType == FirestoreDataType.map || selectedType == FirestoreDataType.array || (selectedType == FirestoreDataType.auto && (detectedType == FirestoreDataType.map || detectedType == FirestoreDataType.array)))) {
                    if (!_isValidJson(currentValue)) {
                      ToastService.showError('Invalid JSON structure');
                      return;
                    }
                  }
                  
                  _confirmAction(
                    'Add Field',
                    'Are you sure you want to add "$newKey" as ${detectedType.name == 'isNull' ? 'null' : detectedType.name}?',
                    () {
                      setState(() {
                        _data[newKey] = finalValue;
                        _deletions.remove(newKey);
                      });
                      Get.back();
                    },
                  );
                },
                child: const Text('Add Field'),
              ),
            ],
          );
        },
      ),
    );
  }

  dynamic _getDefaultValueForType(FirestoreDataType type) {
    switch (type) {
      case FirestoreDataType.auto: return '';
      case FirestoreDataType.boolean: return false;
      case FirestoreDataType.int64: return 0;
      case FirestoreDataType.double: return 0.0;
      case FirestoreDataType.timestamp: return DateTime.now().toIso8601String();
      case FirestoreDataType.map: return '{}';
      case FirestoreDataType.array: return '[]';
      case FirestoreDataType.isNull: return null;
      default: return '';
    }
  }

  bool _isValidJson(dynamic value) {
    if (value is! String) return true;
    if (value.isEmpty) return false;
    try {
      jsonDecode(value);
      return true;
    } catch (_) {
      return false;
    }
  }

  dynamic _parseTypedValue(FirestoreDataType type, dynamic value) {
    if (type == FirestoreDataType.map || type == FirestoreDataType.array) {
      if (value is String) return jsonDecode(value);
    }
    if (type == FirestoreDataType.int64) {
      if (value is int) return value;
      return int.tryParse(value.toString()) ?? 0;
    }
    if (type == FirestoreDataType.double) {
      if (value is num) return value.toDouble();
      return double.tryParse(value.toString()) ?? 0.0;
    }
    if (type == FirestoreDataType.boolean) {
      if (value is bool) return value;
      return value.toString().toLowerCase() == 'true';
    }
    if (type == FirestoreDataType.isNull) return null;
    return value;
  }

  Widget _buildValueInput(FirestoreDataType type, dynamic currentValue, Function(dynamic) onChanged, StateSetter setDialogState, {TextEditingController? controller}) {
    if (type == FirestoreDataType.auto) {
      return TextField(
        controller: controller,
        decoration: const InputDecoration(
          labelText: 'Value', 
          hintText: 'Type true, 12, null, or {"a":1}...',
          border: OutlineInputBorder()
        ),
        onChanged: onChanged,
      );
    }

    switch (type) {
      case FirestoreDataType.string:
        return TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'String Value', border: OutlineInputBorder()),
          onChanged: onChanged,
        );
      case FirestoreDataType.int64:
        return TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'Integer (int64) Value', border: OutlineInputBorder()),
          keyboardType: const TextInputType.numberWithOptions(signed: true),
          onChanged: onChanged,
        );
      case FirestoreDataType.double:
        return TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'Double Value', border: OutlineInputBorder()),
          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
          onChanged: onChanged,
        );
      case FirestoreDataType.boolean:
        return Row(
          children: [
            const Text('Value (Boolean): '),
            Switch(value: (currentValue as bool), onChanged: (val) {
              setDialogState(() => onChanged(val));
            }),
          ],
        );
      case FirestoreDataType.isNull:
        return const Center(child: Padding(
          padding: EdgeInsets.all(8.0),
          child: Text('Value will be set to (null)', style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic)),
        ));
      case FirestoreDataType.timestamp:
        return ListTile(
          title: Text(_formatValue(currentValue)),
          subtitle: const Text('Tap to change timestamp'),
          trailing: const Icon(Icons.calendar_month),
          tileColor: Colors.grey[50],
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          onTap: () async {
            final date = await showDatePicker(
              context: context,
              initialDate: DateTime.parse(currentValue as String),
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
            );
            if (date != null) {
              final time = await showTimePicker(
                context: context, 
                initialTime: TimeOfDay.fromDateTime(DateTime.parse(currentValue))
              );
              if (time != null) {
                final dt = DateTime(date.year, date.month, date.day, time.hour, time.minute);
                setDialogState(() => onChanged(dt.toIso8601String()));
              } else {
                setDialogState(() => onChanged(date.toIso8601String()));
              }
            }
          },
        );
      case FirestoreDataType.map:
      case FirestoreDataType.array:
        return TextField(
          decoration: InputDecoration(
            labelText: '${type.name.capitalizeFirst} JSON',
            helperText: 'Valid JSON required (e.g. {"key": "value"} or [1, 2])',
            border: const OutlineInputBorder(),
          ),
          maxLines: 5,
          controller: controller,
          onChanged: onChanged,
        );
      default: return const SizedBox.shrink();
    }
  }

  void _editField(String key, dynamic currentValue) {
    FirestoreDataType selectedType = _getFirestoreType(currentValue);
    dynamic tempValue = currentValue;

    // For initial display if it's map/array, convert to string for the editor
    if (selectedType == FirestoreDataType.map || selectedType == FirestoreDataType.array) {
      tempValue = jsonEncode(currentValue);
    }

    final TextEditingController valueController = TextEditingController(text: tempValue?.toString() ?? '');

    Get.dialog(
      StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: Text('Edit "$key"'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          enabled: false,
                          decoration: const InputDecoration(
                            labelText: 'Field',
                            border: OutlineInputBorder(),
                            fillColor: Color(0xFFF5F5F5),
                            filled: true,
                          ),
                          controller: TextEditingController(text: key),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12.0),
                        child: Text("=", style: TextStyle(fontSize: 20, color: Colors.grey)),
                      ),
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<FirestoreDataType>(
                          value: selectedType,
                          decoration: const InputDecoration(labelText: 'Type', border: OutlineInputBorder()),
                          items: FirestoreDataType.values.where((t) => t != FirestoreDataType.auto).map((t) {
                            String label = t.name;
                            if (t == FirestoreDataType.isNull) label = 'Empty (null)';
                            if (t == FirestoreDataType.int64) label = 'Integer';
                            if (t == FirestoreDataType.boolean) label = 'Boolean (Yes/No)';
                            return DropdownMenuItem(value: t, child: Text(label));
                          }).toList(),
                          onChanged: (val) => setDialogState(() {
                            selectedType = val!;
                            tempValue = _getDefaultValueForType(selectedType);
                            valueController.text = tempValue?.toString() ?? '';
                          }),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const Text("Value", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey)),
                  const SizedBox(height: 8),
                  _buildValueInput(selectedType, tempValue, (val) => tempValue = val, setDialogState, controller: valueController),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () {
                  if (selectedType == FirestoreDataType.map || selectedType == FirestoreDataType.array) {
                    if (!_isValidJson(tempValue)) {
                      ToastService.showError('Invalid JSON');
                      return;
                    }
                  }
                  
                  _confirmAction(
                    'Confirm Update',
                    'Do you want to update the value and type of "$key"?',
                    () {
                      setState(() => _data[key] = _parseTypedValue(selectedType, tempValue));
                      Get.back();
                    },
                  );
                },
                child: const Text('Update'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _confirmDeleteField(String key) {
    _confirmAction(
      'Confirm Deletion',
      'Are you sure you want to delete the field "$key"? This cannot be undone easily.',
      () {
        setState(() => _deletions.add(key));
      },
    );
  }

  void _confirmAction(String title, String message, VoidCallback onConfirm) {
    Get.dialog(
      AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              Get.back();
              onConfirm();
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red[50], foregroundColor: Colors.red),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveChanges() async {
    setState(() => _isSaving = true);
    try {
      final updates = <String, dynamic>{};
      for (final key in _data.keys) {
        if (_deletions.contains(key)) continue;
        
        if (!widget.initialData.containsKey(key) || _isDataChanged(widget.initialData[key], _data[key])) {
          updates[key] = _data[key];
        }
      }

      if (widget.onSave != null) {
        await widget.onSave!(updates, _deletions);
        ToastService.showSuccess('Document saved successfully');
        Get.back();
        return;
      }

      final result = await _masterService.updateDocument(
        collection: widget.collection,
        id: widget.documentId,
        updates: updates,
        deletions: _deletions,
      );

      if (result['success'] == true) {
        ToastService.showSuccess('Document updated successfully');
        Get.back();
      }
    } catch (e) {
      ToastService.showError('Save failed: $e');
    } finally {
      setState(() => _isSaving = false);
    }
  }

  bool _isDataChanged(dynamic oldVal, dynamic newVal) {
    if (oldVal is Map || oldVal is List) {
      return jsonEncode(oldVal) != jsonEncode(newVal);
    }
    return oldVal != newVal;
  }
}
