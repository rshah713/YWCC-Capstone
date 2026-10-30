<cfscript>
role = "";

if (structKeyExists(session, role)) {
    role = session.role;
}

</cfscript>

<cfoutput>
    <h1>Placeholder dash for #role# until we get the calendar page</h1>
</cfoutput>
