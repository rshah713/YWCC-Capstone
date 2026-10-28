/**
 * Same functions as CalendarData.cfc, but reads fictional data from the JSON test file
 * instead of the database, so the calendar can be tried without a database connection.
 * Each function returns the same columns as its database version.
 */
component {

    variables.filePath = getDirectoryFromPath(getCurrentTemplatePath()) & "../../test-data/calendar-view/calendar-test-data.json";

    // Load the JSON file once, when the component is created
    public CalendarTestData function init() {
        variables.data = isAvailable() ? deserializeJSON(fileRead(variables.filePath)) : {};
        return this;
    }

    // False if the test file isn't on this computer (it isn't in git)
    public boolean function isAvailable() {
        return fileExists(variables.filePath);
    }

    // The person whose calendar it is: must be in "user" and in "doctor" or "patient"
    public query function getPerson(required string role, required numeric userId) {
        var q = queryNew("user_id,first_name,last_name", "bigint,varchar,varchar");
        var person = findBy(variables.data.user, "user_id", arguments.userId);
        var inRole = findBy(variables.data[checkRole(arguments.role)], "user_id", arguments.userId);
        if (!structIsEmpty(person) && !structIsEmpty(inRole)) {
            queryAddRow(q, {user_id: person.user_id, first_name: person.first_name, last_name: person.last_name});
        }
        return q;
    }

    // Appointments that start in the date range, sorted by time,
    // with the other person's name and the meeting summary if one exists
    public query function getAppointments(required string role, required numeric userId, required date rangeStart, required date rangeEnd) {
        var isDoctor = checkRole(arguments.role) == "doctor";
        var myCol = isDoctor ? "doctor_user_id" : "patient_user_id";
        var otherCol = isDoctor ? "patient_user_id" : "doctor_user_id";
        var matches = inRange(variables.data.appointment, myCol, arguments.userId, "start_dtz", arguments.rangeStart, arguments.rangeEnd);

        var q = queryNew(
            "appointment_id,meeting_title,start_dtz,end_dtz,jitsi_room_name,has_patient_recording_consent,other_first_name,other_last_name,meeting_summary",
            "bigint,varchar,timestamp,timestamp,varchar,bit,varchar,varchar,varchar");
        for (var a in matches) {
            var other = findBy(variables.data.user, "user_id", a[otherCol]);
            if (structIsEmpty(other)) continue;  // same as the database INNER JOIN
            var notes = findBy(variables.data.meeting_notes, "appointment_id", a.appointment_id);
            queryAddRow(q, {
                appointment_id: a.appointment_id,
                meeting_title: a.meeting_title,
                start_dtz: parseDateTime(a.start_dtz),
                end_dtz: parseDateTime(a.end_dtz),
                jitsi_room_name: a.jitsi_room_name,
                has_patient_recording_consent: a.has_patient_recording_consent,
                other_first_name: other.first_name,
                other_last_name: other.last_name,
                meeting_summary: structKeyExists(notes, "meeting_summary") ? notes.meeting_summary : ""
            });
        }
        return q;
    }

    // A patient's medication reminders in the date range, sorted by time,
    // with the prescription each one belongs to
    public query function getReminders(required numeric userId, required date rangeStart, required date rangeEnd) {
        var matches = inRange(variables.data.medication_reminder, "patient_user_id", arguments.userId, "reminder_dtz", arguments.rangeStart, arguments.rangeEnd);

        var q = queryNew(
            "reminder_id,reminder_dtz,prescription_id,name,dosage_amount,dosage_unit,instructions",
            "bigint,timestamp,bigint,varchar,bigint,varchar,varchar");
        for (var r in matches) {
            var rx = findBy(variables.data.prescription, "prescription_id", r.prescription_id);
            if (structIsEmpty(rx)) continue;  // same as the database INNER JOIN
            queryAddRow(q, {
                reminder_id: r.id,
                reminder_dtz: parseDateTime(r.reminder_dtz),
                prescription_id: rx.prescription_id,
                name: rx.name,
                dosage_amount: rx.dosage_amount,
                dosage_unit: rx.dosage_unit,
                instructions: rx.instructions
            });
        }
        return q;
    }

    // First row where row[key] equals value, or an empty struct if none
    private struct function findBy(required array rows, required string key, required any value) {
        for (var row in arguments.rows) {
            if (row[arguments.key] == arguments.value) return row;
        }
        return {};
    }

    // Rows for this user whose date falls in the range, sorted by that date
    private array function inRange(required array rows, required string userCol, required numeric userId, required string dateCol, required date rangeStart, required date rangeEnd) {
        var matches = arguments.rows.filter(function(row) {
            var at = parseDateTime(row[dateCol]);
            return row[userCol] == userId && at >= rangeStart && at < rangeEnd;
        });
        arraySort(matches, function(x, y) {
            return dateCompare(parseDateTime(x[dateCol]), parseDateTime(y[dateCol]));
        });
        return matches;
    }

    // Only "doctor" or "patient" are allowed
    private string function checkRole(required string role) {
        if (!listFindNoCase("doctor,patient", arguments.role)) {
            throw(message = "Role must be doctor or patient.");
        }
        return lCase(arguments.role);
    }
}
