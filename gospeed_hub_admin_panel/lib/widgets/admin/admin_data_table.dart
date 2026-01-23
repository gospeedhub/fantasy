import 'package:flutter/material.dart';
import '../../utils/responsive.dart';

/// Reusable data table widget for admin screens
class AdminDataTable extends StatelessWidget {
  final List<String> columns;
  final List<List<String>> rows;
  final bool isSortable;
  final Function(int)? onRowTap;
  final Function(int, int)? onSort;

  const AdminDataTable({
    super.key,
    required this.columns,
    required this.rows,
    this.isSortable = false,
    this.onRowTap,
    this.onSort,
  });

  @override
  Widget build(BuildContext context) {
    if (Responsive.isMobile(context)) {
      return _buildMobileList(context);
    } else {
      return _buildDesktopTable(context);
    }
  }

  Widget _buildMobileList(BuildContext context) {
    return ListView.builder(
      shrinkWrap: true,
      itemCount: rows.length,
      itemBuilder: (context, index) {
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: InkWell(
            onTap: onRowTap != null ? () => onRowTap!(index) : null,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: rows[index].asMap().entries.map((entry) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 100,
                          child: Text(
                            entry.key < columns.length
                                ? columns[entry.key]
                                : '',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            entry.value,
                            style: const TextStyle(fontSize: 14),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDesktopTable(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: columns.map((column) {
          return DataColumn(
            label: Text(
              column,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            onSort: isSortable && onSort != null
                ? (columnIndex, ascending) {
                    onSort!(columnIndex, ascending ? 1 : -1);
                  }
                : null,
          );
        }).toList(),
        rows: rows.map((row) {
          return DataRow(
            cells: row.map((cell) => DataCell(Text(cell))).toList(),
            onSelectChanged: onRowTap != null
                ? (selected) {
                    if (selected == true) {
                      onRowTap!(rows.indexOf(row));
                    }
                  }
                : null,
          );
        }).toList(),
      ),
    );
  }
}

