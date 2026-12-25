/* global AdditionalsWikiToolbar, AdditionalsSelect */
/* exported additionalsMacroButton */

/* Macro button of the wiki toolbar: a menu of the macros the page offers, the
   chosen one goes around the selection. Only what is selected goes into the
   macro. Enclosing the whole line instead would swallow text the user did not
   mean to wrap, which is plain to see in the visual editor. The menu goes
   away after a choice, with Escape or a click outside of it. The toolbar of
   Redmine 7.1 has a macro button of its own, there only the visual editor
   offers this one. */
function additionalsMacroButton(macroList) {
  function openMenu(context) {
    AdditionalsSelect.menu({
      anchor: context.button,
      entries: macroList.map((macro) => ({ id: macro, text: macro })),
      onSelect: (item) => context.wrapSelection(`{{${item.id}(`, ')}}'),
    });
  }

  AdditionalsWikiToolbar.register('macros', { title: 'Macro', onClick: openMenu, coreButton: 'macro' });
}
