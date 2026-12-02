/// 一次文件选择结果；字节已完整读入内存。
class EmployeeContractFilePick {
  const EmployeeContractFilePick({required this.fileName, required this.bytes});

  final String fileName;
  final List<int> bytes;
}
