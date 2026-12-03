<!--- Auth: redirect unsigned-in visitors to sign-in --->
<cfinclude template="../templates/auth_wall.cfm">

<!--- Doctor-only: patients and any other role go to the post-login page --->
<cfscript>
    if (session.role NEQ "doctor") {
        location(url="/" & application.authSuccessRedirect, addToken=false);
    }
</cfscript>

<cfset message = "">
<cfset messageIsSuccess = false>
<cfif structKeyExists(url, "saved") AND url.saved EQ "1">
    <cfset message = "Prescription saved.">
    <cfset messageIsSuccess = true>
</cfif>

<cfif structKeyExists(form, "submitted")>
    <cfset errors = []>
    <cfif NOT len(trim(form.patient_user_id)) OR NOT isValid("integer", form.patient_user_id)>
        <cfset arrayAppend(errors, "Please select a patient.")>
    </cfif>
    <cfif NOT len(trim(form.name))>
        <cfset arrayAppend(errors, "Medication name is required.")>
    </cfif>
    <!--- Dosage is typed as one value like "2 mg", "500 mg" or "1 tablet".
          It's split into the number (dosage_amount) and the unit (dosage_unit) to save.
          dosage_amount is a whole-number (bigint) column, so decimals are rejected instead of being cut off. --->
    <cfset dosageText = structKeyExists(form, "dosage") ? trim(form.dosage) : "">
    <cfset dosageAmount = "">
    <cfset dosageUnit = "">
    <cfset dosageParts = reFind("^([0-9]+)\s*([A-Za-z].*)$", dosageText, 1, true)>
    <cfif dosageParts.pos[1] GT 0>
        <cfset dosageAmount = mid(dosageText, dosageParts.pos[2], dosageParts.len[2])>
        <cfset dosageUnit = trim(mid(dosageText, dosageParts.pos[3], dosageParts.len[3]))>
    </cfif>
    <cfif NOT len(dosageText)>
        <cfset arrayAppend(errors, "Dosage is required, like 2 mg or 1 tablet.")>
    <cfelseif reFind("^[0-9]*[.,][0-9]", dosageText)>
        <cfset arrayAppend(errors, "Dosage must be a whole number for now. Use a smaller unit instead, like 500 mg instead of 0.5 g.")>
    <cfelseif NOT len(dosageAmount)>
        <cfset arrayAppend(errors, "Enter the dosage as a whole number and a unit, like 2 mg or 1 tablet.")>
    <cfelseif val(dosageAmount) LTE 0>
        <cfset arrayAppend(errors, "Dosage must be greater than 0.")>
    <cfelseif len(dosageUnit) GT 50>
        <cfset arrayAppend(errors, "The dosage unit is too long.")>
    </cfif>
    <cfif NOT structKeyExists(form, "total_medication_count") OR NOT len(trim(form.total_medication_count)) OR NOT isValid("integer", trim(form.total_medication_count))>
        <cfset arrayAppend(errors, "Total quantity must be a whole number.")>
    <cfelseif form.total_medication_count LT 0>
        <cfset arrayAppend(errors, "Total quantity cannot be negative.")>
    </cfif>
    <cfif NOT len(trim(form.instructions))>
        <cfset arrayAppend(errors, "Instructions are required.")>
    </cfif>
    <cfif NOT len(trim(form.start_date)) OR NOT isDate(form.start_date)>
        <cfset arrayAppend(errors, "Start date is required.")>
    <cfelseif dateCompare(form.start_date, application.userToday()) LT 0>
        <cfset arrayAppend(errors, "Start date cannot be in the past.")>
    </cfif>
    <cfif NOT len(trim(form.end_date)) OR NOT isDate(form.end_date)>
        <cfset arrayAppend(errors, "End date is required.")>
    <cfelseif len(trim(form.start_date)) AND isDate(form.start_date) AND dateCompare(form.end_date, form.start_date) LT 0>
        <cfset arrayAppend(errors, "End date cannot be before start date.")>
    </cfif>

    <cfif NOT arrayLen(errors)>
    <cftry>
        <cftransaction>
            <cfquery datasource="medical_management_app">
                INSERT INTO prescription (
                    prescription_id,
                    name,
                    instructions,
                    dosage_amount,
                    dosage_unit,
                    total_medication_count,
                    start_datetz,
                    end_datetz,
                    doctor_user_id,
                    patient_user_id
                )
                SELECT ISNULL(MAX(prescription_id), 0) + 1,
                    <cfqueryparam value="#form.name#" cfsqltype="cf_sql_varchar">,
                    <cfqueryparam value="#form.instructions#" cfsqltype="cf_sql_varchar">,
                    <cfqueryparam value="#dosageAmount#" cfsqltype="cf_sql_bigint">,
                    <cfqueryparam value="#dosageUnit#" cfsqltype="cf_sql_varchar">,
                    <cfqueryparam value="#form.total_medication_count#" cfsqltype="cf_sql_integer">,
                    <cfqueryparam value="#form.start_date#" cfsqltype="cf_sql_date">,
                    <cfqueryparam value="#form.end_date#" cfsqltype="cf_sql_date">,
                    <cfqueryparam value="#session.user_id#" cfsqltype="cf_sql_bigint">,
                    <cfqueryparam value="#form.patient_user_id#" cfsqltype="cf_sql_bigint">
                FROM prescription WITH (UPDLOCK, HOLDLOCK)
            </cfquery>
        </cftransaction>
        <!--- Redirect after saving, so a refresh or a second click can't save it again --->
        <cflocation url="prescription-entry.cfm?saved=1" addtoken="false">
    <cfcatch type="database">
        <cfset message = "Something went wrong saving the prescription. Please try again.">
    </cfcatch>
    </cftry>
    <cfelse>
        <cfset message = "Please fix the following: " & arrayToList(errors, " / ")>
    </cfif>
</cfif>

<!--- Load all patients for the dropdown --->
<cfquery name="patients" datasource="medical_management_app">
    SELECT p.user_id, u.first_name, u.last_name
    FROM dbo.patient p
    INNER JOIN dbo.[user] u ON u.user_id = p.user_id
    ORDER BY u.last_name, u.first_name
</cfquery>

<!DOCTYPE html>
<html>
<head>
    <cfinclude template="../templates/sharedHTMLHead.cfm">
    <title>Prescription Entry</title>
</head>
<body>

<cfinclude template="../templates/navbar.cfm">

<cfoutput>
<div class="page-content page-narrow">
    <h1>Prescription entry</h1>
    <p class="muted">This is saved to the patient's record.</p>

    <cfif message NEQ ""><p class="<cfif messageIsSuccess>notice<cfelse>form-message</cfif>">#encodeForHTML(message)#</p></cfif>

    <form method="post" data-confirm="Save this prescription?" data-confirm-ok="Save prescription">
        <input type="hidden" name="submitted" value="1">

        <cfset selectedPatientId = "">
        <cfif structKeyExists(form, "patient_user_id") AND len(trim(form.patient_user_id))>
            <cfset selectedPatientId = form.patient_user_id>
        <cfelseif structKeyExists(url, "patient_user_id") AND len(trim(url.patient_user_id))>
            <cfset selectedPatientId = url.patient_user_id>
        </cfif>

        <p>
            <label>Patient<br>
            <select name="patient_user_id" data-summary="Patient" required>
                <!--- Empty first choice, so the doctor has to pick a patient on purpose --->
                <option value="" <cfif selectedPatientId EQ "">selected</cfif>>-- Select a patient --</option>
                <cfloop query="patients">
                    <option value="#patients.user_id#"
                        <cfif selectedPatientId EQ patients.user_id>selected</cfif>
                    >#encodeForHTML(patients.last_name & ", " & patients.first_name)#</option>
                </cfloop>
            </select>
            </label>
        </p>

        <p>
            <label>Medication name<br>
            <input type="text" name="name" data-summary="Medication" value="#encodeForHTML(structKeyExists(form, 'name') ? form.name : '')#" required>
            </label>
        </p>

        <p>
            <label>Dosage, whole numbers only (e.g. 2 mg, 500 mg, 1 tablet)<br>
            <input type="text" name="dosage" data-summary="Dosage" placeholder="2 mg" maxlength="60" value="#encodeForHTML(structKeyExists(form, 'dosage') ? form.dosage : '')#" required>
            </label>
        </p>

        <p>
            <label>Total quantity (e.g. tablets)<br>
            <input type="number" name="total_medication_count" data-summary="Quantity" min="0" step="1" value="#encodeForHTML(structKeyExists(form, 'total_medication_count') ? form.total_medication_count : '')#" required>
            </label>
        </p>

        <p>
            <label>Instructions<br>
            <textarea name="instructions" data-summary="Instructions" rows="3" required>#encodeForHTML(structKeyExists(form, 'instructions') ? form.instructions : '')#</textarea>
            </label>
        </p>

        <p>
            <label>Start date<br>
            <input type="date" name="start_date" data-summary="Start date" value="#encodeForHTML(structKeyExists(form, 'start_date') ? form.start_date : application.userToday())#" required>
            </label>
        </p>

        <p>
            <label>End date<br>
            <input type="date" name="end_date" data-summary="End date" value="#encodeForHTML(structKeyExists(form, 'end_date') ? form.end_date : '')#" required>
            </label>
        </p>

        <p>
            <input type="submit" value="Submit">
        </p>
    </form>
</div>
</cfoutput>

</body>
</html>