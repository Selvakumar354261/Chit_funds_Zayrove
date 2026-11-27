import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api.dart';
import '../format.dart';
import '../i18n.dart';
import '../models.dart';
import '../theme.dart';
import '../transliterate.dart';
import 'common.dart';
import 'file_viewer.dart';

const _maxFile = 8 * 1024 * 1024;
const _docHint = {'aadhaar': '12 digits', 'pan': 'e.g. ABCDE1234F'}; // translated where shown

class _PickedFile {
  final String name;
  final Uint8List bytes;
  final String type;
  _PickedFile(this.name, this.bytes, this.type);
}

String? _typeFor(String name) {
  final n = name.toLowerCase();
  if (n.endsWith('.png')) return 'image/png';
  if (n.endsWith('.webp')) return 'image/webp';
  if (n.endsWith('.pdf')) return 'application/pdf';
  if (n.endsWith('.jpg') || n.endsWith('.jpeg') || n.endsWith('.heic')) return 'image/jpeg';
  return null;
}

/// New / edit member. Pops with the saved Member.
class MemberFormPage extends StatefulWidget {
  final Member? member;
  const MemberFormPage({super.key, this.member});

  @override
  State<MemberFormPage> createState() => _MemberFormPageState();
}

class _MemberFormPageState extends State<MemberFormPage> {
  final _form = GlobalKey<FormState>();
  late Member? _current = widget.member;
  late final _name = TextEditingController(text: widget.member?.name);
  // Tamil name: saved value, else converted from the English name; follows the English
  // field as you type until you edit it yourself
  late final _nameTa = TextEditingController(
      text: (widget.member?.nameTa?.trim().isNotEmpty ?? false)
          ? widget.member!.nameTa
          : toTamil(widget.member?.name ?? ''));
  late bool _nameTaEdited = widget.member?.nameTa?.trim().isNotEmpty ?? false;
  late final _phone = TextEditingController(text: widget.member?.phone);
  late final _address = TextEditingController(text: widget.member?.address);
  late final _docNumber = TextEditingController(text: widget.member?.idDocNumber);
  late final _chequeNo = TextEditingController(text: widget.member?.chequeNo);
  late final _referredBy = TextEditingController(text: widget.member?.referredBy);
  late bool _isSelf = widget.member?.isSelf ?? false;
  late String? _docType = widget.member?.idDocType;
  late bool _chequeLeaf = widget.member?.chequeLeaf ?? false;
  _PickedFile? _docFile;
  _PickedFile? _photo;
  String? _error;
  bool _busy = false;

  /// A member created here whose upload failed still exists, so the caller must hear about it.
  void _close() => Navigator.pop(context, _current != null && widget.member == null ? _current : null);

  Future<void> _pickPhoto(ImageSource src) async {
    final x = await ImagePicker().pickImage(source: src, maxWidth: 1200, imageQuality: 85);
    if (x == null) return;
    final b = await x.readAsBytes();
    _setFile(b, x.name, (f) => _photo = f, imageOnly: true);
  }

  Future<void> _pickDoc() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.photo_camera_outlined), title: Text(tr('Take photo')), onTap: () => Navigator.pop(c, 'camera')),
          ListTile(leading: const Icon(Icons.photo_library_outlined), title: Text(tr('Choose from gallery')), onTap: () => Navigator.pop(c, 'gallery')),
          ListTile(leading: const Icon(Icons.picture_as_pdf_outlined), title: Text(tr('Choose PDF / file')), onTap: () => Navigator.pop(c, 'file')),
        ]),
      ),
    );
    if (choice == null) return;
    if (choice == 'file') {
      final f = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
      );
      if (f == null) return;
      _setFile(await f.readAsBytes(), f.name, (x) => _docFile = x);
    } else {
      final x = await ImagePicker().pickImage(
        source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 2000,
        imageQuality: 85,
      );
      if (x == null) return;
      _setFile(await x.readAsBytes(), x.name, (f) => _docFile = f);
    }
  }

  void _setFile(Uint8List bytes, String name, void Function(_PickedFile) set, {bool imageOnly = false}) {
    // image_picker re-encodes to JPEG, so an unknown extension from it is still a JPEG
    final type = _typeFor(name) ?? 'image/jpeg';
    setState(() {
      if (bytes.length > _maxFile) {
        _error = tr('{name} is larger than 8 MB', {'name': name});
      } else if (imageOnly && type == 'application/pdf') {
        _error = tr('Photo must be an image');
      } else {
        _error = null;
        set(_PickedFile(name, bytes, type));
      }
    });
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final body = {
      'name': _name.text.trim(),
      'name_ta': _nameTa.text.trim().isEmpty ? null : _nameTa.text.trim(),
      'phone': _phone.text.trim(),
      'address': _address.text.trim(),
      'id_doc_type': _docType,
      'id_doc_number': _docNumber.text.trim(),
      'cheque_leaf': _chequeLeaf,
      'cheque_no': _chequeLeaf && _chequeNo.text.trim().isNotEmpty ? _chequeNo.text.trim() : null,
      'referred_by': _referredBy.text.trim().isEmpty ? null : _referredBy.text.trim(),
      'is_self': _isSelf,
    };
    try {
      final data = _current != null
          ? await api.put('/members/${_current!.id}', body)
          : await api.post('/members', body);
      _current = Member.fromJson(data);
    } catch (e) {
      setState(() {
        _error = e.toString();
        _busy = false;
      });
      return;
    }
    for (final (kind, f) in [('id_doc', _docFile), ('photo', _photo)]) {
      if (f == null) continue;
      try {
        _current = Member.fromJson(await api.putBytes('/members/${_current!.id}/files/$kind', f.bytes, f.type));
        setState(() => kind == 'photo' ? _photo = null : _docFile = null);
      } catch (e) {
        setState(() {
          _error = tr(kind == 'photo' ? 'Details saved, but photo upload failed: {e}' : 'Details saved, but document upload failed: {e}', {'e': e});
          _busy = false;
        });
        return;
      }
    }
    if (mounted) Navigator.pop(context, _current);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final cur = _current;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: AppBackground(
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(icon: const Icon(Icons.close), onPressed: _close),
            title: Text(cur != null ? tr('Edit member · {code}', {'code': cur.memberCode ?? ''}) : tr('New member')),
          ),
          body: Form(
            key: _form,
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), children: [
              if (_error != null) Banner2(_error!),
              if (cur == null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(tr('Customer ID is generated automatically on save.'), style: TextStyle(color: p.muted)),
                ),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  flex: 3,
                  child: TextFormField(
                    controller: _name,
                    decoration: InputDecoration(labelText: tr('Full name')),
                    textCapitalization: TextCapitalization.words,
                    validator: (v) => v!.trim().isEmpty ? tr('Required') : null,
                    onChanged: (v) {
                      if (!_nameTaEdited) _nameTa.text = toTamil(v.trim());
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: _referredBy,
                    decoration: InputDecoration(labelText: tr('Referred by (optional)')),
                    textCapitalization: TextCapitalization.words,
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameTa,
                decoration: InputDecoration(
                  labelText: tr('Name in Tamil'),
                  helperText: tr('Filled in automatically — correct it if needed'),
                ),
                onChanged: (v) => _nameTaEdited = v.trim().isNotEmpty,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phone,
                decoration: InputDecoration(labelText: tr('Phone'), helperText: tr('10 digits')),
                keyboardType: TextInputType.phone,
                maxLength: 10,
                validator: (v) => RegExp(r'^\d{10}$').hasMatch(v!.trim()) ? null : tr('Enter 10 digits'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _address,
                decoration: InputDecoration(labelText: tr('Address')),
                minLines: 2,
                maxLines: 3,
                validator: (v) => v!.trim().isEmpty ? tr('Required') : null,
              ),
              _FormSection(tr('ID document (any one)')),
              DropdownButtonFormField<String>(
                isExpanded: true, // long Tamil labels must not overflow
                initialValue: _docType,
                decoration: InputDecoration(labelText: tr('Document type')),
                items: [for (final e in idDocLabel.entries) DropdownMenuItem(value: e.key, child: Text(tr(e.value)))],
                onChanged: (v) => setState(() => _docType = v),
                validator: (v) => v == null ? tr('Select a document') : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _docNumber,
                decoration: InputDecoration(labelText: tr('Document number'), helperText: _docHint[_docType] == null ? null : tr(_docHint[_docType]!)),
                keyboardType: _docType == 'aadhaar' ? TextInputType.number : TextInputType.text,
                textCapitalization: _docType == 'pan' ? TextCapitalization.characters : TextCapitalization.none,
                validator: (v) => v!.trim().isEmpty ? tr('Required') : null,
              ),
              const SizedBox(height: 12),
              _FileRow(
                label: tr('Document copy'),
                hint: tr('photo or PDF, max 8 MB'),
                picked: _docFile?.name,
                onPick: _pickDoc,
                onView: cur?.idDocFile != null && _docFile == null
                    ? () => openMemberFile(context, cur!.id, 'id_doc', tr('ID document'))
                    : null,
              ),
              _FormSection(tr('Photo & other details')),
              Row(children: [
                if (_photo != null)
                  CircleAvatar(radius: 32, backgroundImage: MemoryImage(_photo!.bytes))
                else if (cur != null)
                  MemberAvatar(memberId: cur.id, name: nm(cur.name, cur.nameTa), photo: cur.photoFile, size: 64)
                else
                  CircleAvatar(radius: 32, backgroundColor: p.brandSoft, child: Icon(Icons.person, color: p.brand)),
                const SizedBox(width: 14),
                Expanded(
                  child: Wrap(spacing: 8, runSpacing: 8, children: [
                    OutlinedButton.icon(
                      onPressed: () => _pickPhoto(ImageSource.camera),
                      icon: const Icon(Icons.photo_camera_outlined, size: 18),
                      label: Text(tr('Camera')),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _pickPhoto(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: Text(tr('Gallery')),
                    ),
                  ]),
                ),
              ]),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr('Cheque leaf collected')),
                value: _chequeLeaf,
                onChanged: (v) => setState(() => _chequeLeaf = v),
              ),
              if (_chequeLeaf) ...[
                TextFormField(
                  controller: _chequeNo,
                  decoration: InputDecoration(labelText: tr('Cheque no (optional)')),
                ),
                const SizedBox(height: 12),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr('This is me (admin)')),
                subtitle: Text(tr('Installments I pay on my own tickets are taken from My Balance')),
                value: _isSelf,
                onChanged: (v) => setState(() => _isSelf = v),
              ),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: _busy ? null : _save,
                child: Text(_busy ? tr('Saving…') : tr('Save')),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _FormSection extends StatelessWidget {
  final String text;
  const _FormSection(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 22, 2, 10),
        child: Text(text.toUpperCase(),
            style: TextStyle(color: context.pal.muted, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1)),
      );
}

class _FileRow extends StatelessWidget {
  final String label;
  final String hint;
  final String? picked;
  final VoidCallback onPick;
  final VoidCallback? onView;
  const _FileRow({required this.label, required this.hint, required this.picked, required this.onPick, this.onView});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('$label  ·  $hint', style: TextStyle(color: p.muted, fontSize: 12.5)),
      const SizedBox(height: 6),
      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        OutlinedButton.icon(onPressed: onPick, icon: const Icon(Icons.upload_file, size: 18), label: Text(tr('Choose'))),
        if (onView != null) OutlinedButton(onPressed: onView, child: Text(tr('View uploaded'))),
        if (picked != null)
          Text(picked!, style: TextStyle(color: p.ok, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
      ]),
    ]);
  }
}
