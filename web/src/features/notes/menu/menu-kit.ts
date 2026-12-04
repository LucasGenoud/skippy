import {
  DropdownMenuItem,
  DropdownMenuRadioGroup,
  DropdownMenuRadioItem,
  DropdownMenuSeparator,
  DropdownMenuSub,
  DropdownMenuSubContent,
  DropdownMenuSubTrigger,
} from "@/components/ui/dropdown-menu";
import {
  ContextMenuItem,
  ContextMenuRadioGroup,
  ContextMenuRadioItem,
  ContextMenuSeparator,
  ContextMenuSub,
  ContextMenuSubContent,
  ContextMenuSubTrigger,
} from "@/components/ui/context-menu";

/**
 * The menu's rows are the same whether they drop down from the "more" button
 * or open at the pointer on a right-click; only the primitives differ.
 */
export interface MenuKit {
  readonly Item: typeof DropdownMenuItem;
  readonly Sub: typeof DropdownMenuSub;
  readonly SubTrigger: typeof DropdownMenuSubTrigger;
  readonly SubContent: typeof DropdownMenuSubContent;
  readonly RadioGroup: typeof DropdownMenuRadioGroup;
  readonly RadioItem: typeof DropdownMenuRadioItem;
  readonly Separator: typeof DropdownMenuSeparator;
}

export const DROPDOWN_KIT: MenuKit = {
  Item: DropdownMenuItem,
  Sub: DropdownMenuSub,
  SubTrigger: DropdownMenuSubTrigger,
  SubContent: DropdownMenuSubContent,
  RadioGroup: DropdownMenuRadioGroup,
  RadioItem: DropdownMenuRadioItem,
  Separator: DropdownMenuSeparator,
};

// The context-menu primitives take the same props as their dropdown twins.
export const CONTEXT_KIT: MenuKit = {
  Item: ContextMenuItem as unknown as typeof DropdownMenuItem,
  Sub: ContextMenuSub as unknown as typeof DropdownMenuSub,
  SubTrigger: ContextMenuSubTrigger as unknown as typeof DropdownMenuSubTrigger,
  SubContent: ContextMenuSubContent as unknown as typeof DropdownMenuSubContent,
  RadioGroup: ContextMenuRadioGroup as unknown as typeof DropdownMenuRadioGroup,
  RadioItem: ContextMenuRadioItem as unknown as typeof DropdownMenuRadioItem,
  Separator: ContextMenuSeparator as unknown as typeof DropdownMenuSeparator,
};
