import 'package:flutter/cupertino.dart';

import '../../core/theme/app_theme.dart';

/// Nội dung các trang chính sách. Viết theo đúng cách app đang hoạt động
/// (dữ liệu nào được thu, ai thấy, xoá tài khoản thì mất gì). Đổi hành vi app
/// thì sửa lại ở đây. Bản nháp: cần người có chuyên môn pháp lý duyệt trước khi phát hành.
abstract final class LegalInfo {
  static const effectiveDate = '03/12/2026';

  /// Kênh liên hệ chính thức. Điền email/địa chỉ pháp nhân thật trước khi phát hành.
  static const contact = 'email hỗ trợ ghi trên trang SparMate ở App Store và Google Play';
}

sealed class LegalBlock {
  const LegalBlock();
}

class LegalParagraph extends LegalBlock {
  const LegalParagraph(this.text);
  final String text;
}

class LegalBullets extends LegalBlock {
  const LegalBullets(this.items);
  final List<String> items;
}

/// Đoạn nổi bật (khung màu), dùng cho điều quan trọng nhất của mục.
class LegalCallout extends LegalBlock {
  const LegalCallout(this.text, {this.icon = CupertinoIcons.exclamationmark_triangle_fill});
  final String text;
  final IconData icon;
}

class LegalSection {
  const LegalSection(this.heading, this.blocks);
  final String heading;
  final List<LegalBlock> blocks;
}

class LegalDoc {
  const LegalDoc({
    required this.slug,
    required this.title,
    required this.icon,
    required this.color,
    required this.summary,
    required this.sections,
  });

  final String slug;
  final String title;
  final IconData icon;
  final Color color;

  /// Tóm tắt ngắn ở đầu trang, đọc trong 10 giây.
  final List<String> summary;
  final List<LegalSection> sections;

  static LegalDoc? bySlug(String slug) => all.where((d) => d.slug == slug).firstOrNull;

  static const all = [terms, privacy, safety, community];

  // ───────────────────────── Điều khoản sử dụng ─────────────────────────

  static const terms = LegalDoc(
    slug: 'terms',
    title: 'Điều khoản sử dụng',
    icon: CupertinoIcons.doc_text_fill,
    color: AppColors.info,
    summary: [
      'Bạn phải đủ 18 tuổi và dùng thông tin thật.',
      'SparMate chỉ giúp hai người tìm nhau. Buổi tập là do hai bên tự thoả thuận và tự chịu trách nhiệm.',
      'Vi phạm luật an toàn hoặc tiêu chuẩn cộng đồng có thể bị khoá tài khoản.',
    ],
    sections: [
      LegalSection('1. Chấp nhận điều khoản', [
        LegalParagraph(
          'Khi tạo tài khoản hoặc dùng SparMate, bạn đồng ý với Điều khoản sử dụng này, Chính sách quyền riêng tư, '
          'Luật đấu tập an toàn và Tiêu chuẩn cộng đồng. Nếu không đồng ý, vui lòng không dùng app.',
        ),
      ]),
      LegalSection('2. Ai được dùng SparMate', [
        LegalBullets([
          'Bạn từ đủ 18 tuổi trở lên. App kiểm tra năm sinh và từ chối hồ sơ dưới 18 tuổi.',
          'Mỗi người chỉ một tài khoản, đứng tên chính mình.',
          'Bạn không bị SparMate khoá tài khoản trước đó.',
          'Bạn đủ sức khoẻ để tập luyện thể thao đối kháng. Nếu có bệnh lý, hãy hỏi ý kiến bác sĩ trước.',
        ]),
      ]),
      LegalSection('3. SparMate làm gì và không làm gì', [
        LegalParagraph(
          'SparMate là ứng dụng kết nối người tập võ để đấu tập (sparring) với nhau: gợi ý đối thủ, nhắn tin, '
          'hẹn lịch tại phòng tập, ghi kết quả và tính điểm Elo.',
        ),
        LegalCallout(
          'SparMate không tổ chức, không giám sát và không có mặt tại các buổi tập. Hai bên tự thoả thuận '
          'và tự chịu trách nhiệm về buổi tập của mình.',
        ),
        LegalParagraph(
          'Thông tin phòng tập (giờ mở cửa, có người giám sát hay không) chỉ để tham khảo. Hãy xác nhận trực tiếp '
          'với phòng tập trước khi đến.',
        ),
      ]),
      LegalSection('4. Tài khoản và bảo mật', [
        LegalBullets([
          'Giữ bí mật mật khẩu và không chia sẻ tài khoản.',
          'Bạn chịu trách nhiệm cho mọi hoạt động diễn ra trên tài khoản của mình.',
          'Nếu nghi ngờ bị lộ mật khẩu, hãy đổi ngay trong Cài đặt. Khi đổi mật khẩu, mọi thiết bị khác sẽ bị đăng xuất.',
        ]),
      ]),
      LegalSection('5. Nội dung của bạn', [
        LegalParagraph(
          'Ảnh, phần giới thiệu và tin nhắn vẫn thuộc về bạn. Bạn cho phép SparMate lưu trữ và hiển thị chúng '
          'trong app để dịch vụ hoạt động (ví dụ: hiện ảnh trên thẻ võ sĩ cho người khác xem).',
        ),
        LegalParagraph('Bạn chỉ đăng nội dung mà mình có quyền đăng. Ảnh hồ sơ phải là ảnh của chính bạn.'),
      ]),
      LegalSection('6. Kết quả trận và điểm Elo', [
        LegalBullets([
          'Sau buổi tập, mỗi bên tự báo kết quả. Elo chỉ thay đổi khi hai bên báo giống nhau.',
          'Nếu hai bên báo khác nhau, trận chuyển sang trạng thái tranh chấp: hai bên có thể báo lại, hoặc người kiểm duyệt sẽ phân xử.',
          'Elo và bảng xếp hạng chỉ để vui và tham khảo, không phải đẳng cấp hay chứng nhận chính thức.',
          'SparMate có thể điều chỉnh hoặc huỷ kết quả bị dàn xếp hay gian lận.',
        ]),
      ]),
      LegalSection('7. Gói Premium', [
        LegalParagraph(
          'Premium là gói trả phí, mở thêm: nhiều lượt Thách đấu mỗi ngày hơn, xem ai đã Chiến bạn, '
          'hoàn tác lượt quẹt không giới hạn thời gian và huy hiệu Premium. Giá luôn hiện rõ trước khi bạn xác nhận mua.',
        ),
        LegalBullets([
          'Gói có thời hạn 1 tháng hoặc 1 năm. Mua thêm khi còn hạn thì thời gian được cộng nối tiếp, không mất ngày nào.',
          'Khi thanh toán qua App Store hoặc Google Play, việc thu tiền, tự động gia hạn và hoàn tiền theo chính sách của cửa hàng đó. '
              'Muốn dừng gia hạn, hãy tắt trong cài đặt tài khoản cửa hàng ít nhất 24 giờ trước khi hết hạn.',
          'Premium không ảnh hưởng tới Elo, bảng xếp hạng, thứ tự gợi ý đối thủ hay cách xử lý vi phạm.',
          'Tài khoản bị khoá vì vi phạm không được hoàn tiền phần thời gian còn lại, trừ khi pháp luật quy định khác.',
          'Xoá tài khoản sẽ chấm dứt Premium. Nếu đang tự gia hạn qua cửa hàng, hãy huỷ gia hạn ở cửa hàng trước để không bị trừ tiền tiếp.',
        ]),
      ]),
      LegalSection('8. Rủi ro và giới hạn trách nhiệm', [
        LegalParagraph(
          'Võ thuật đối kháng luôn có nguy cơ chấn thương, kể cả khi tập đúng cách. Bạn hiểu và tự nguyện chấp nhận '
          'rủi ro này khi tham gia đấu tập.',
        ),
        LegalParagraph(
          'Trong phạm vi pháp luật cho phép, SparMate không chịu trách nhiệm về chấn thương, thiệt hại tài sản '
          'hay tranh chấp phát sinh giữa người dùng trong hoặc ngoài buổi tập. App được cung cấp “như hiện có”, '
          'có thể gián đoạn hoặc thay đổi tính năng.',
        ),
      ]),
      LegalSection('9. Kiểm duyệt và xử lý vi phạm', [
        LegalParagraph('Tuỳ mức độ vi phạm, SparMate có thể:'),
        LegalBullets([
          'nhắc nhở, xoá nội dung vi phạm;',
          'gỡ dấu xác minh danh tính;',
          'khoá tài khoản tạm thời hoặc vĩnh viễn;',
          'cung cấp thông tin cho cơ quan có thẩm quyền khi pháp luật yêu cầu.',
        ]),
      ]),
      LegalSection('10. Chấm dứt', [
        LegalParagraph(
          'Bạn có thể xoá tài khoản bất cứ lúc nào trong Cài đặt. Tài khoản và dữ liệu liên quan sẽ bị xoá vĩnh viễn '
          'như mô tả trong Chính sách quyền riêng tư.',
        ),
      ]),
      LegalSection('11. Thay đổi điều khoản', [
        LegalParagraph(
          'Khi điều khoản thay đổi đáng kể, chúng tôi sẽ thông báo trong app trước khi áp dụng. '
          'Tiếp tục dùng app sau ngày hiệu lực nghĩa là bạn đồng ý với bản mới.',
        ),
      ]),
      LegalSection('12. Luật áp dụng và liên hệ', [
        LegalParagraph(
          'Điều khoản này được điều chỉnh theo pháp luật Việt Nam. Mọi câu hỏi, vui lòng liên hệ qua ${LegalInfo.contact}.',
        ),
      ]),
    ],
  );

  // ───────────────────────── Chính sách quyền riêng tư ─────────────────────────

  static const privacy = LegalDoc(
    slug: 'privacy',
    title: 'Chính sách quyền riêng tư',
    icon: CupertinoIcons.hand_raised_fill,
    color: AppColors.indigo,
    summary: [
      'Người khác chỉ thấy khoảng cách tới bạn, không bao giờ thấy toạ độ chính xác.',
      'Ảnh selfie xác minh không công khai. Chỉ người duyệt được xem.',
      'Chúng tôi không bán dữ liệu của bạn. Xoá tài khoản là xoá vĩnh viễn.',
    ],
    sections: [
      LegalSection('1. Phạm vi', [
        LegalParagraph(
          'Chính sách này giải thích SparMate thu thập dữ liệu nào, dùng vào việc gì, ai được xem và bạn có những quyền gì. '
          'Chúng tôi xử lý dữ liệu cá nhân theo quy định pháp luật Việt Nam về bảo vệ dữ liệu cá nhân.',
        ),
      ]),
      LegalSection('2. Dữ liệu chúng tôi thu thập', [
        LegalBullets([
          'Tài khoản: email, biệt danh và mật khẩu. Mật khẩu chỉ được lưu ở dạng đã băm, không ai đọc được.',
          'Hồ sơ võ sĩ: năm sinh, cân nặng, chiều cao, thế đứng, trình độ, môn võ, phần giới thiệu, ảnh và bộ lọc ghép đối thủ.',
          'Vị trí: toạ độ của bạn, chỉ khi bạn cho phép và bấm “Cập nhật vị trí”. App không theo dõi vị trí ngầm.',
          'Xác minh danh tính: ảnh selfie làm theo tư thế ngẫu nhiên, chỉ khi bạn chủ động gửi.',
          'Hoạt động: lượt Chiến / Né / Thách đấu, kèo, tin nhắn, lịch hẹn, kết quả trận, đánh giá và điểm Elo.',
          'An toàn: báo cáo bạn gửi hoặc bị gửi, danh sách người bạn chặn.',
          'Gói Premium: gói đã mua, số tiền, thời hạn và mã giao dịch. Chúng tôi không nhận và không lưu số thẻ thanh toán của bạn.',
          'Kỹ thuật: phiên đăng nhập, và mã thiết bị để gửi thông báo nếu bạn bật thông báo.',
        ]),
        LegalParagraph(
          'Trên máy của bạn, app chỉ lưu khoá đăng nhập và lựa chọn giao diện, trong bộ nhớ an toàn của hệ điều hành.',
        ),
      ]),
      LegalSection('3. Chúng tôi dùng dữ liệu để', [
        LegalBullets([
          'gợi ý đối thủ hợp môn, hợp cân và trong bán kính bạn chọn;',
          'cho hai người đã chốt kèo nhắn tin và hẹn trận;',
          'tính Elo, thành tích và bảng xếp hạng;',
          'xác minh hồ sơ là người thật, xử lý báo cáo và giữ cộng đồng an toàn;',
          'ghi nhận gói Premium và mở các quyền lợi đi kèm;',
          'gửi mã đặt lại mật khẩu và thông báo trong app.',
        ]),
        LegalParagraph('Chúng tôi không dùng dữ liệu của bạn để quảng cáo và không bán dữ liệu cho bất kỳ ai.'),
      ]),
      LegalSection('4. Người dùng khác thấy gì', [
        LegalBullets([
          'Thẻ võ sĩ: biệt danh, tuổi, ảnh, cân nặng, chiều cao, thế đứng, trình độ, môn võ, phần giới thiệu, Elo, thành tích và dấu xác minh.',
          'Khoảng cách gần đúng tới bạn. Toạ độ chính xác không bao giờ được hiển thị.',
          'Bảng xếp hạng: biệt danh, ảnh, Elo và thành tích.',
          'Huy hiệu Premium, nếu bạn đang dùng gói.',
          'Tin nhắn và lịch hẹn: chỉ hai người trong kèo đó.',
        ]),
        LegalParagraph('Email, năm sinh cụ thể và ảnh selfie xác minh không bao giờ hiển thị cho người dùng khác.'),
      ]),
      LegalSection('5. Ai trong SparMate được xem dữ liệu', [
        LegalParagraph(
          'Chỉ một số ít quản trị viên được cấp quyền, đăng nhập bằng tài khoản riêng có xác thực hai lớp, '
          'và mọi thao tác của họ đều được ghi nhật ký.',
        ),
        LegalBullets([
          'Ảnh selfie xác minh không có đường dẫn công khai. Chỉ người duyệt xem để so với ảnh hồ sơ.',
          'Khi có báo cáo, người kiểm duyệt xem những thông tin cần thiết để xử lý vụ việc.',
        ]),
      ]),
      LegalSection('6. Chia sẻ với bên thứ ba', [
        LegalBullets([
          'Nhà cung cấp hạ tầng (máy chủ, gửi email), chỉ để vận hành dịch vụ và theo chỉ dẫn của chúng tôi.',
          'Cơ quan nhà nước có thẩm quyền, khi pháp luật yêu cầu.',
        ]),
      ]),
      LegalSection('7. Bảo mật', [
        LegalBullets([
          'Kết nối được mã hoá. Mật khẩu được băm.',
          'Mã đặt lại mật khẩu hết hạn sau 15 phút và bị khoá nếu nhập sai nhiều lần.',
          'Khi đổi mật khẩu, mọi phiên đăng nhập khác bị thu hồi.',
        ]),
        LegalParagraph(
          'Không hệ thống nào an toàn tuyệt đối. Nếu có sự cố ảnh hưởng tới dữ liệu của bạn, chúng tôi sẽ thông báo theo quy định.',
        ),
      ]),
      LegalSection('8. Lưu trữ và xoá', [
        LegalParagraph('Dữ liệu được giữ trong thời gian tài khoản còn hoạt động.'),
        LegalCallout(
          'Khi bạn xoá tài khoản, hồ sơ, ảnh, selfie xác minh, kèo, tin nhắn và lịch sử trận bị xoá vĩnh viễn, '
          'không thể khôi phục. Đối thủ sẽ thấy kèo với bạn biến mất.',
          icon: CupertinoIcons.trash_fill,
        ),
        LegalParagraph('Một số bản ghi tối thiểu có thể được giữ lâu hơn nếu pháp luật yêu cầu.'),
      ]),
      LegalSection('9. Quyền của bạn', [
        LegalBullets([
          'Xem và sửa hồ sơ bất cứ lúc nào trong tab Hồ sơ.',
          'Từ chối hoặc thu hồi quyền vị trí bất cứ lúc nào trong cài đặt của điện thoại.',
          'Chặn hoặc báo cáo bất kỳ ai. Người bị chặn không được thông báo.',
          'Xoá tài khoản và toàn bộ dữ liệu trong Cài đặt.',
          'Yêu cầu cung cấp, đính chính hoặc hạn chế xử lý dữ liệu qua kênh liên hệ bên dưới.',
        ]),
      ]),
      LegalSection('10. Người dưới 18 tuổi', [
        LegalParagraph(
          'SparMate không dành cho người dưới 18 tuổi. Nếu phát hiện tài khoản của người chưa đủ tuổi, chúng tôi sẽ xoá tài khoản đó.',
        ),
      ]),
      LegalSection('11. Thay đổi và liên hệ', [
        LegalParagraph(
          'Khi chính sách thay đổi đáng kể, chúng tôi sẽ thông báo trong app. Câu hỏi về quyền riêng tư, '
          'vui lòng liên hệ qua ${LegalInfo.contact}.',
        ),
      ]),
    ],
  );

  // ───────────────────────── Luật đấu tập an toàn ─────────────────────────

  static const safety = LegalDoc(
    slug: 'safety',
    title: 'Luật đấu tập an toàn',
    icon: CupertinoIcons.shield_lefthalf_fill,
    color: AppColors.success,
    summary: [
      'Chỉ đấu tập tự nguyện, tại phòng tập, có đồ bảo hộ và người giám sát.',
      'Dừng ngay khi đối phương xin thua, khi người giám sát hô dừng hoặc khi có chấn thương.',
      'Đấu tập là để cùng tiến bộ, không phải để hạ gục nhau.',
    ],
    sections: [
      LegalSection('1. Trước buổi tập', [
        LegalBullets([
          'Hẹn tại phòng tập, ưu tiên nơi có nhãn “Có giám sát”. Không đấu ở đường phố, công viên hay nhà riêng.',
          'Thống nhất trong chat: môn, luật (được đánh vào đâu, có quật ngã hay khoá siết không), cường độ, số hiệp và thời gian mỗi hiệp.',
          'Lần đầu gặp, hãy báo cho người thân biết bạn đi đâu, gặp ai.',
          'Không tham gia khi đang ốm, đang chấn thương, thiếu ngủ, hoặc đã uống rượu bia hay dùng chất kích thích.',
        ]),
      ]),
      LegalSection('2. Đồ bảo hộ tối thiểu', [
        LegalBullets([
          'Bảo vệ răng (bắt buộc với mọi môn có đòn đánh).',
          'Găng phù hợp môn và băng tay.',
          'Bảo vệ hạ bộ.',
          'Mũ bảo hộ, bảo vệ ống chân khi tập đá. Áo rashguard hoặc võ phục khi tập vật, BJJ.',
        ]),
      ]),
      LegalSection('3. Trong buổi tập', [
        LegalCallout(
          'Dừng ngay lập tức khi đối phương vỗ tay hoặc nói xin thua, khi người giám sát hô dừng, '
          'hoặc khi một trong hai người bị chấn thương.',
          icon: CupertinoIcons.hand_raised_fill,
        ),
        LegalBullets([
          'Giữ đúng cường độ đã thống nhất. Đấu tập không phải trận đấu thật.',
          'Ra đòn có kiểm soát, nhất là khi chênh lệch cân nặng hoặc trình độ.',
          'Khoá siết từ từ và cho đối phương thời gian xin thua.',
          'Nghỉ giữa hiệp, uống nước, kiểm tra tình trạng của nhau.',
        ]),
      ]),
      LegalSection('4. Những điều không được làm', [
        LegalBullets([
          'Đấu ăn tiền, cá cược hay đấu “sống còn”.',
          'Đòn cấm theo luật đã thoả thuận, đòn vào gáy, khớp gối hay mắt.',
          'Cố ý gây chấn thương, trả đũa hoặc tiếp tục sau khi đã xin thua.',
          'Quay phim hoặc chụp ảnh đối phương khi chưa được đồng ý.',
        ]),
      ]),
      LegalSection('5. Khi có sự cố', [
        LegalBullets([
          'Chấn thương nặng, mất ý thức, nghi chấn thương đầu hay cổ: gọi cấp cứu 115 ngay, không di chuyển người bị thương.',
          'Bị đe doạ hoặc hành hung: rời khỏi nơi đó và gọi công an 113.',
          'Sau đó, báo cáo người dùng trong app để đội kiểm duyệt xử lý. Báo cáo cũng tự động chặn người đó.',
        ]),
      ]),
    ],
  );

  // ───────────────────────── Tiêu chuẩn cộng đồng ─────────────────────────

  static const community = LegalDoc(
    slug: 'community',
    title: 'Tiêu chuẩn cộng đồng',
    icon: CupertinoIcons.person_2_fill,
    color: AppColors.warning,
    summary: [
      'Tôn trọng đối thủ, trên sàn tập lẫn trong chat.',
      'Hồ sơ thật, kết quả thật.',
      'Thách đấu là để tập luyện, không phải để gây hấn.',
    ],
    sections: [
      LegalSection('Tôn trọng', [
        LegalBullets([
          'Không xúc phạm, đe doạ, quấy rối hay phân biệt đối xử theo giới tính, vùng miền, tôn giáo hay ngoại hình.',
          'Không nhắn tin hay gửi nội dung khiêu dâm, gợi dục. Không tán tỉnh khi người kia không muốn.',
          'Bị từ chối hay bị huỷ kèo thì cho qua, đừng nhắn tin dồn dập.',
        ]),
      ]),
      LegalSection('Trung thực', [
        LegalBullets([
          'Dùng ảnh của chính bạn. Không giả mạo người khác hay võ sĩ nổi tiếng.',
          'Ghi đúng cân nặng, trình độ và thành tích để ghép cặp được an toàn.',
          'Báo đúng kết quả trận. Không dàn xếp kết quả hay dùng tài khoản phụ để đẩy Elo.',
        ]),
      ]),
      LegalSection('Đấu tập, không gây hấn', [
        LegalBullets([
          'Không dùng SparMate để hẹn đánh nhau, “solo” ngoài đường hay thanh toán ân oán.',
          'Không khiêu khích, cổ vũ bạo lực hay khoe việc gây thương tích cho người khác.',
        ]),
      ]),
      LegalSection('Không spam, không lừa đảo', [
        LegalBullets([
          'Không quảng cáo, bán hàng, kêu gọi đầu tư hay chuyển tiền.',
          'Không gửi đường link lạ hoặc xin mật khẩu, mã xác nhận.',
        ]),
      ]),
      LegalSection('Khi thấy vi phạm', [
        LegalParagraph(
          'Bấm Báo cáo trên thẻ võ sĩ hoặc trong chat. Người bị báo cáo không biết ai báo, và hai bên sẽ tự động chặn nhau. '
          'Đội kiểm duyệt xem xét mọi báo cáo và có thể nhắc nhở, gỡ dấu xác minh hoặc khoá tài khoản.',
        ),
      ]),
    ],
  );
}
