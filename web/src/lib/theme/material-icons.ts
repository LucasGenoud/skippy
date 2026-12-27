import { createLucideIcon } from "lucide-react";
import { MATERIAL_CODEPOINTS } from "./material-codepoints";

export type { LucideIcon, LucideProps } from "lucide-react";

/** Render the same glyph as Flutter while keeping the app's SVG icon API. */
export function materialIcon(name: keyof typeof MATERIAL_CODEPOINTS) {
  return createLucideIcon(name.replaceAll("_", "-"), [
    [
      "text",
      {
        x: "0",
        y: "24",
        fontSize: "24",
        fontFamily: "Skippy Material Icons",
        fontWeight: "400",
        fill: "currentColor",
        stroke: "none",
        "aria-hidden": "true",
        children: String.fromCodePoint(MATERIAL_CODEPOINTS[name]),
      },
    ],
  ]);
}

export const AlarmClock = materialIcon("alarm_outlined");
export const AlarmClockCheck = materialIcon("alarm_on_outlined");
export const Archive = materialIcon("archive_outlined");
export const ArchiveArrowUp = materialIcon("unarchive_outlined");
export const ArchiveRestore = materialIcon("unarchive_outlined");
export const ArrowDownLeft = materialIcon("south_west");
export const ArrowLeft = materialIcon("arrow_back");
export const ArrowRightLeft = materialIcon("swap_horiz");
export const ArrowUp = materialIcon("arrow_upward");
export const ArrowUpDown = materialIcon("swap_vert");
export const ArrowUpRight = materialIcon("open_in_new");
export const AudioLines = materialIcon("graphic_eq");
export const AutoBrightness = materialIcon("brightness_auto_outlined");
export const BadgeCheck = materialIcon("verified_outlined");
export const Ban = materialIcon("block");
export const Bell = materialIcon("notifications_outlined");
export const BellOff = materialIcon("notifications_off_outlined");
export const BellPlus = materialIcon("notification_add_outlined");
export const BellRing = materialIcon("notifications_active_outlined");
export const Bold = materialIcon("format_bold");
export const Bookmark = materialIcon("bookmark_outline");
export const BookmarkCheck = materialIcon("bookmark_added_outlined");
export const BookmarkPlus = materialIcon("bookmark_add_outlined");
export const Bot = materialIcon("smart_toy_outlined");
export const Brush = materialIcon("brush_outlined");
export const CalendarClock = materialIcon("edit_calendar_outlined");
export const CalendarDays = materialIcon("calendar_today_outlined");
export const ChartColumn = materialIcon("bar_chart_outlined");
export const Check = materialIcon("check");
export const CheckCheck = materialIcon("done_all");
export const CheckIcon = materialIcon("check");
export const CheckSquare = materialIcon("check_box_outlined");
export const ChevronDown = materialIcon("expand_more");
export const ChevronDownIcon = materialIcon("expand_more");
export const ChevronLeft = materialIcon("chevron_left");
export const ChevronLeftIcon = materialIcon("chevron_left");
export const ChevronRight = materialIcon("chevron_right");
export const ChevronRightIcon = materialIcon("chevron_right");
export const ChevronUpIcon = materialIcon("expand_less");
export const ChevronsLeft = materialIcon("first_page");
export const ChevronsRight = materialIcon("last_page");
export const Circle = materialIcon("radio_button_unchecked");
export const CircleAlert = materialIcon("error_outline");
export const CircleCheck = materialIcon("check_circle_outline");
export const CirclePlus = materialIcon("add_circle_outline");
export const Clock = materialIcon("schedule_outlined");
export const CloudCheck = materialIcon("cloud_done_outlined");
export const CloudOff = materialIcon("cloud_off_outlined");
export const FillColor = materialIcon("format_color_fill");
export const RoundedCloudCheck = materialIcon("cloud_done_rounded");
export const RoundedCloudOff = materialIcon("cloud_off_rounded");
export const RoundedError = materialIcon("error_rounded");
export const RoundedSync = materialIcon("sync_rounded");
export const Code = materialIcon("code");
export const Columns3 = materialIcon("view_column_outlined");
export const Copy = materialIcon("content_copy_outlined");
export const CopyPlus = materialIcon("library_add_outlined");
export const Download = materialIcon("download_outlined");
export const DropletOff = materialIcon("format_color_reset_outlined");
export const Ellipsis = materialIcon("more_horiz");
export const EllipsisVertical = materialIcon("more_vert");
export const Eraser = materialIcon("backspace_outlined");
export const ExternalLink = materialIcon("open_in_new");
export const Eye = materialIcon("visibility_outlined");
export const EyeOff = materialIcon("visibility_off_outlined");
export const File = materialIcon("insert_drive_file_outlined");
export const FilePen = materialIcon("edit_note_outlined");
export const FilePlus2 = materialIcon("note_add_outlined");
export const FileText = materialIcon("article_outlined");
export const FileUp = materialIcon("upload_file_outlined");
export const FilledBookmark = materialIcon("bookmark");
export const FilledFolder = materialIcon("folder");
export const FilledPencil = materialIcon("edit");
export const FilledPin = materialIcon("push_pin");
export const FilledTag = materialIcon("label");
export const Flag = materialIcon("flag_outlined");
export const Folder = materialIcon("folder_outlined");
export const FolderInput = materialIcon("drive_file_move_outlined");
export const Funnel = materialIcon("filter_alt_outlined");
export const Globe = materialIcon("language_outlined");
export const GlobeLock = materialIcon("public_off_outlined");
export const GripVertical = materialIcon("drag_indicator");
export const History = materialIcon("history");
export const IdCard = materialIcon("badge_outlined");
export const Image = materialIcon("image_outlined");
export const ImageOff = materialIcon("broken_image_outlined");
export const ImagePlus = materialIcon("add_photo_alternate_outlined");
export const ImageUp = materialIcon("file_upload_outlined");
export const Inbox = materialIcon("inbox_outlined");
export const Infinity = materialIcon("all_inclusive");
export const Info = materialIcon("info_outline");
export const Italic = materialIcon("format_italic");
export const Kanban = materialIcon("view_kanban_outlined");
export const KeyRound = materialIcon("key_outlined");
export const Keyboard = materialIcon("keyboard_outlined");
export const Languages = materialIcon("translate");
export const Layers = materialIcon("layers_outlined");
export const LayoutDashboard = materialIcon("dashboard_outlined");
export const LayoutGrid = materialIcon("grid_view_outlined");
export const Link = materialIcon("link");
export const Link2 = materialIcon("link");
export const Link2Off = materialIcon("link_off");
export const LinkIcon = materialIcon("link");
export const List = materialIcon("view_list_outlined");
export const ListChecks = materialIcon("checklist");
export const ListOrdered = materialIcon("format_list_numbered");
export const ListTodo = materialIcon("checklist");
export const LoaderCircle = materialIcon("sync_rounded");
export const Lock = materialIcon("lock_outline");
export const LockKeyhole = materialIcon("lock_outline");
export const LogIn = materialIcon("login_outlined");
export const LogOut = materialIcon("logout");
export const LooksOne = materialIcon("looks_one_outlined");
export const Mail = materialIcon("email_outlined");
export const MailCheck = materialIcon("mark_email_read_outlined");
export const MapPin = materialIcon("location_on_outlined");
export const MapPinFilled = materialIcon("location_on");
export const MapPinOff = materialIcon("location_off_outlined");
export const MapPinPlus = materialIcon("add_location_alt_outlined");
export const MapPinX = materialIcon("location_disabled_outlined");
export const Maximize2 = materialIcon("open_in_full");
export const Menu = materialIcon("menu");
export const MessageSquarePlus = materialIcon("add_comment_outlined");
export const MessagesSquare = materialIcon("forum_outlined");
export const Mic = materialIcon("mic_none");
export const MicOff = materialIcon("mic_off_outlined");
export const Minimize2 = materialIcon("close_fullscreen");
export const Minus = materialIcon("remove");
export const Monitor = materialIcon("desktop_windows_outlined");
export const Moon = materialIcon("dark_mode_outlined");
export const MoreHorizontal = materialIcon("more_horiz");
export const Navigation = materialIcon("near_me");
export const NotebookPen = materialIcon("edit_note_outlined");
export const Package = materialIcon("inventory_2_outlined");
export const Palette = materialIcon("palette_outlined");
export const Paperclip = materialIcon("attach_file");
export const Pause = materialIcon("pause");
export const PenLine = materialIcon("edit_outlined");
export const Pencil = materialIcon("edit_outlined");
export const PencilLine = materialIcon("edit_outlined");
export const PencilOff = materialIcon("edit_off_outlined");
export const Pin = materialIcon("push_pin_outlined");
export const PinOff = materialIcon("push_pin_outlined");
export const Place = materialIcon("place_outlined");
export const Play = materialIcon("play_arrow");
export const Plus = materialIcon("add");
export const Quote = materialIcon("format_quote_outlined");
export const Redo2 = materialIcon("redo");
export const RefreshCw = materialIcon("refresh");
export const Repeat = materialIcon("repeat");
export const RotateCcw = materialIcon("restore");
export const Rows3 = materialIcon("view_agenda_outlined");
export const Scan = materialIcon("crop_free");
export const ScanSearch = materialIcon("image_search_outlined");
export const Search = materialIcon("search");
export const SearchIcon = materialIcon("search");
export const SearchX = materialIcon("search_off");
export const Send = materialIcon("send_outlined");
export const Server = materialIcon("dns_outlined");
export const Settings = materialIcon("settings_outlined");
export const Share = materialIcon("ios_share");
export const Shield = materialIcon("shield_outlined");
export const SlidersHorizontal = materialIcon("tune");
export const Smartphone = materialIcon("phone_iphone");
export const Sparkles = materialIcon("auto_awesome_outlined");
export const Square = materialIcon("check_box_outline_blank");
export const SquareCode = materialIcon("data_object");
export const SquareDashed = materialIcon("select_all");
export const SquareKanban = materialIcon("view_kanban_outlined");
export const StickyNote = materialIcon("sticky_note_2_outlined");
export const Strikethrough = materialIcon("strikethrough_s");
export const Sun = materialIcon("light_mode_outlined");
export const SunMoon = materialIcon("brightness_6_outlined");
export const Tag = materialIcon("label_outline");
export const Target = materialIcon("track_changes");
export const Text = materialIcon("short_text");
export const TextColor = materialIcon("format_color_text");
export const Trash2 = materialIcon("delete_outline");
export const TriangleAlert = materialIcon("warning_amber_outlined");
export const Type = materialIcon("text_fields");
export const Undo2 = materialIcon("undo");
export const Unlink = materialIcon("link_off");
export const User = materialIcon("person_outline");
export const LayoutTemplate = materialIcon("dashboard_customize_outlined");
export const UserCircle = materialIcon("account_circle_outlined");
export const UserOff = materialIcon("person_off_outlined");
export const UserPlus = materialIcon("person_add_alt_outlined");
export const Users = materialIcon("group_outlined");
export const WandSparkles = materialIcon("auto_fix_high_outlined");
export const X = materialIcon("close");
export const XIcon = materialIcon("close");
export const Zap = materialIcon("bolt_outlined");

/**
 * The Markdown mark (an M and a down arrow in a frame); Material has no glyph
 * for it. Filled, like the Material glyphs around it, and the same outline as
 * the Flutter app's `SkippyIcons.markdown` (`scripts/build-icon-font.py`).
 */
export const MarkdownMark = createLucideIcon("markdown-mark", [
  [
    "path",
    {
      d: "M4.5 4.5H19.5Q23 4.5 23 8V16Q23 19.5 19.5 19.5H4.5Q1 19.5 1 16V8Q1 4.5 4.5 4.5ZM4.5 6.5Q3 6.5 3 8V16Q3 17.5 4.5 17.5H19.5Q21 17.5 21 16V8Q21 6.5 19.5 6.5ZM4.5 15.5V8.5H6.5L8.5 11.1L10.5 8.5H12.5V15.5H10.5V11.5L8.5 14.1L6.5 11.5V15.5ZM16.5 15.5L13.5 12.1H15.5V8.5H17.5V12.1H19.5Z",
      fill: "currentColor",
      stroke: "none",
      key: "mark",
    },
  ],
]);
