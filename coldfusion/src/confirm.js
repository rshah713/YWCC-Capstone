(function () {
    var dialog;
    var titleEl;
    var detailEl;
    var summaryEl;
    var okBtn;

    function ensureDialog() {
        if (dialog) return;

        dialog = document.createElement("dialog");
        dialog.className = "confirm-dialog";
        dialog.innerHTML =
            '<form method="dialog">' +
                '<h2 class="confirm-title"></h2>' +
                '<p class="confirm-detail" hidden></p>' +
                '<ul class="confirm-summary" hidden></ul>' +
                '<div class="confirm-actions">' +
                    '<button type="submit" value="cancel">Go back</button>' +
                    '<button type="submit" value="ok" class="confirm-ok">Confirm</button>' +
                '</div>' +
            '</form>';

        titleEl = dialog.querySelector(".confirm-title");
        detailEl = dialog.querySelector(".confirm-detail");
        summaryEl = dialog.querySelector(".confirm-summary");
        okBtn = dialog.querySelector(".confirm-ok");
        document.body.appendChild(dialog);

        dialog.addEventListener("click", function (event) {
            if (event.target === dialog) dialog.close("cancel");
        });
    }

    function fieldValue(el) {
        var value = "";
        if (el.tagName === "SELECT") {
            if (!el.value) return "";
            var option = el.options[el.selectedIndex];
            value = option ? option.text : el.value;
        } else {
            value = el.value || "";
        }
        value = value.replace(/\s+/g, " ").trim();
        if (el.type === "datetime-local") value = value.replace("T", " ");
        if (value.length > 140) value = value.slice(0, 137) + "...";
        return value;
    }

    function fillSummary(form) {
        summaryEl.replaceChildren();
        var fields = form.querySelectorAll("[data-summary]");
        for (var i = 0; i < fields.length; i++) {
            var value = fieldValue(fields[i]);
            if (!value) continue;
            var item = document.createElement("li");
            var label = document.createElement("span");
            label.className = "confirm-label";
            label.textContent = fields[i].getAttribute("data-summary");
            item.appendChild(label);
            item.appendChild(document.createTextNode(value));
            summaryEl.appendChild(item);
        }
        summaryEl.hidden = summaryEl.children.length === 0;
    }

    function ask(form) {
        ensureDialog();
        titleEl.textContent = form.getAttribute("data-confirm") || "Please confirm";
        var detail = form.getAttribute("data-confirm-detail") || "";
        detailEl.textContent = detail;
        detailEl.hidden = detail === "";
        okBtn.textContent = form.getAttribute("data-confirm-ok") || "Confirm";
        okBtn.classList.toggle("is-danger", form.getAttribute("data-confirm-tone") === "danger");
        fillSummary(form);

        return new Promise(function (resolve) {
            function onClose() {
                dialog.removeEventListener("close", onClose);
                resolve(dialog.returnValue === "ok");
            }
            dialog.addEventListener("close", onClose);
            dialog.showModal();
            okBtn.focus();
        });
    }

    document.addEventListener("submit", function (event) {
        var form = event.target;
        if (!form || !form.getAttribute || !form.hasAttribute("data-confirm")) return;

        if (form.getAttribute("data-confirming") === "yes") {
            form.removeAttribute("data-confirming");
            return;
        }

        event.preventDefault();
        event.stopPropagation();

        ask(form).then(function (ok) {
            if (!ok) return;
            form.setAttribute("data-confirming", "yes");
            var submitted = false;
            form.addEventListener("submit", function () { submitted = true; }, { capture: true, once: true });
            if (event.submitter && typeof form.requestSubmit === "function") {
                form.requestSubmit(event.submitter);
            } else if (typeof form.requestSubmit === "function") {
                form.requestSubmit();
            } else {
                form.submit();
            }
            if (!submitted) form.removeAttribute("data-confirming");
        });
    }, true);
})();
