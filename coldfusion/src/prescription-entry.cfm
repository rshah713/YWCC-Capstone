<cfset dsn = "medical_management_app">


<cfset message = "">

<cfif structKeyExists(form, "submitted")>
    <cfset errors = []>
    <cfif NOT len(trim(form.name))>
        <cfset arrayAppend(errors, "Medication name is required.")>
    </cfif>
    <cfif NOT len(trim(form.dosage_amount)) OR NOT isNumeric(form.dosage_amount)>
        <cfset arrayAppend(errors, "Dosage amount must be a number.")>
    </cfif>
    <cfif NOT len(trim(form.dosage_unit))>
        <cfset arrayAppend(errors, "Dosage unit is required.")>
    </cfif>
    <cfif NOT len(trim(form.instructions))>
        <cfset arrayAppend(errors, "Instructions are required.")>
    </cfif>
    <cfif NOT len(trim(form.start_date)) OR NOT isDate(form.start_date)>
        <cfset arrayAppend(errors, "Start date is required.")>
    <cfelseif dateCompare(form.start_date, dateFormat(now(), "yyyy-mm-dd")) LT 0>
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
            <cfquery datasource="#dsn#">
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
                    <cfqueryparam value="#form.dosage_amount#" cfsqltype="cf_sql_decimal">,
                    <cfqueryparam value="#form.dosage_unit#" cfsqltype="cf_sql_varchar">,
                    0,
                    TODATETIMEOFFSET(CAST(<cfqueryparam value="#form.start_date#" cfsqltype="cf_sql_varchar"> AS datetime2), 0),
                    TODATETIMEOFFSET(CAST(<cfqueryparam value="#form.end_date#" cfsqltype="cf_sql_varchar"> AS datetime2), 0),
                    2,
                    <cfqueryparam value="#form.patient_user_id#" cfsqltype="cf_sql_bigint">
                FROM prescription WITH (UPDLOCK, HOLDLOCK)
            </cfquery>
        </cftransaction>
        <cfset message = "Prescription saved.">
    <cfcatch type="database">
        <cfset message = "Error: #cfcatch.message# #cfcatch.detail#">
    </cfcatch>
    </cftry>
    <cfelse>
        <cfset message = "Please fix the following: " & arrayToList(errors, " / ")>
    </cfif>
</cfif>

<!DOCTYPE html>
<html>
<head>
    <title>Prescription Entry</title>
</head>
<body>

<div>
    <span>[Logo]</span>
    <strong>[Company Title]</strong> - Medication Management System
    <span style="float:right;">Doctor workspace &nbsp; [User Icon]</span>
</div>

<hr>

<nav style="display:flex; justify-content:space-evenly; text-align:center;">
    <a href="#">My Profile</a>
    <a href="#">Patient Search</a>
    <strong>Prescription Entry</strong>
    <a href="#">Calendar / Telehealth</a>
</nav>

<hr>

<h1>Prescription Entry</h1>

<cfoutput>
<cfif message NEQ ""><p style="color:red;">#message#</p></cfif>

<form method="post">
    <input type="hidden" name="submitted" value="1">

    <p>
        <label>Patient<br>
        <select name="patient_user_id">
            <option value="1">test test</option>
        </select>
        </label>
    </p>

    <p>
        <label>Medication name<br>
        <input type="text" name="name" value="" required>
        </label>
    </p>

    <p>
        <label>Dosage amount<br>
        <input type="text" name="dosage_amount" value="0" required>
        </label>
    </p>

    <p>
        <label>Dosage unit (e.g. mg, tablet)<br>
        <input type="text" name="dosage_unit" value="tablet" required>
        </label>
    </p>

    <p>
        <label>Instructions<br>
        <textarea name="instructions" rows="3" cols="40" required></textarea>
        </label>
    </p>

    <p>
        <label>Start date<br>
        <input type="date" name="start_date" value="#dateFormat(now(), 'yyyy-mm-dd')#" required>
        </label>
    </p>

    <p>
        <label>End date<br>
        <input type="date" name="end_date" value="" required>
        </label>
    </p>

    <p>
        <input type="submit" value="Submit">
    </p>
</form>
</cfoutput>


<!--- TEMP: debug dump, remove before final commit --->
<cfquery name="debugRx" datasource="#dsn#">
    SELECT TOP 5 prescription_id, name, dosage_amount, dosage_unit,
           patient_user_id, doctor_user_id,
           CAST(start_datetz AS date) AS start_date,
           CAST(end_datetz AS date) AS end_date
    FROM prescription
    ORDER BY prescription_id DESC
</cfquery>
<cfdump var="#debugRx#" label="Last 5 prescriptions">

</body>
</html>
